# frozen_string_literal: true

namespace :weby do
  namespace :albums do
    desc 'Remove caches ZIP obsoletos ou órfãos de álbuns (S3/Ceph ou disco local). Use DRY_RUN=0 para apagar.'
    task cleanup_stale_zips: :environment do
      dry_run = ENV.fetch('DRY_RUN', '1') != '0'
      puts "[weby:albums:cleanup_stale_zips] mode=#{dry_run ? 'DRY_RUN' : 'APPLY'}"

      expected_versions = {}
      Album.includes(:site).find_each(batch_size: 200) do |album|
        next unless album.site

        expected_versions[[album.site_id, album.id]] = Weby::AlbumZipService.new(album).version
      end

      scanned = 0
      kept = 0
      obsolete = 0
      errors = 0

      if Weby::AlbumZipService.s3_configured?
        bucket = Weby::AlbumZipService.build_s3_bucket
        bucket.objects(prefix: 'up/').each do |obj|
          match = /\Aup\/(\d+)\/albums\/(\d+)\/cache\/album_(.+)\.zip\z/.match(obj.key)
          next unless match

          scanned += 1
          site_id = match[1].to_i
          album_id = match[2].to_i
          cached_version = match[3]

          if expected_versions[[site_id, album_id]] == cached_version
            kept += 1
          else
            begin
              obj.delete unless dry_run
              obsolete += 1
            rescue StandardError => e
              errors += 1
              warn "[weby:albums:cleanup_stale_zips] failed to delete s3 object for site_id=#{site_id} album_id=#{album_id}: #{e.class}"
            end
          end
        end
      else
        pattern = Weby::AlbumZipService::LOCAL_CACHE_DIR.join('*_*_*.zip').to_s
        Dir.glob(pattern).each do |path|
          basename = File.basename(path)
          match = /\A(\d+)_(\d+)_(.+)\.zip\z/.match(basename)
          next unless match

          scanned += 1
          site_id = match[1].to_i
          album_id = match[2].to_i
          cached_version = match[3]

          if expected_versions[[site_id, album_id]] == cached_version
            kept += 1
          else
            begin
              FileUtils.rm_f(path) unless dry_run
              obsolete += 1
            rescue StandardError => e
              errors += 1
              warn "[weby:albums:cleanup_stale_zips] failed to delete local zip for site_id=#{site_id} album_id=#{album_id}: #{e.class}"
            end
          end
        end
      end

      puts "[weby:albums:cleanup_stale_zips] scanned=#{scanned} kept=#{kept} obsolete=#{obsolete} errors=#{errors}"
    end
  end
end
