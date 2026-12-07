# frozen_string_literal: true

namespace :weby do
  namespace :albums do
    desc 'Remove caches ZIP expirados (> ALBUM_ZIP_CACHE_TTL_DAYS, padrão 1 dia) no S3/MinIO ou disco local. Use DRY_RUN=0 para apagar.'
    task purge_expired_zips: :environment do
      dry_run = ENV.fetch('DRY_RUN', '1') != '0'
      ttl_days = ENV['TTL_DAYS'].to_i
      max_age = ttl_days.positive? ? ttl_days.days.to_i : Weby::AlbumZipService.cache_ttl_seconds

      puts "[weby:albums:purge_expired_zips] mode=#{dry_run ? 'DRY_RUN' : 'APPLY'} max_age_seconds=#{max_age}"
      stats = Weby::AlbumZipService.purge_expired_caches!(max_age: max_age, dry_run: dry_run)
      puts "[weby:albums:purge_expired_zips] scanned=#{stats[:scanned]} expired=#{stats[:expired]} deleted=#{stats[:deleted]} errors=#{stats[:errors]}"
    end

    desc 'Remove caches ZIP obsoletos, expirados ou órfãos de álbuns (prefixo atual cache/albums/ e legado up/.../cache/). Use DRY_RUN=0 para apagar.'
    task cleanup_stale_zips: :environment do
      dry_run = ENV.fetch('DRY_RUN', '1') != '0'
      ttl_days = ENV['TTL_DAYS'].to_i
      max_age = ttl_days.positive? ? ttl_days.days.to_i : Weby::AlbumZipService.cache_ttl_seconds
      now = Time.current

      puts "[weby:albums:cleanup_stale_zips] mode=#{dry_run ? 'DRY_RUN' : 'APPLY'} max_age_seconds=#{max_age}"

      expected_versions = {}
      Album.includes(:site).find_each(batch_size: 200) do |album|
        next unless album.site

        expected_versions[[album.site_id, album.id]] = Weby::AlbumZipService.new(album).version
      end

      scanned = 0
      kept = 0
      obsolete = 0
      expired = 0
      errors = 0

      if Weby::AlbumZipService.s3_configured?
        bucket = Weby::AlbumZipService.build_s3_bucket

        # 1. Prefixo dedicado atual: cache/albums/<site_id>/<album_id>/album_<version>.zip
        bucket.objects(prefix: Weby::AlbumZipService::CACHE_PREFIX_ROOT).each do |obj|
          match = /\Acache\/albums\/(\d+)\/(\d+)\/album_(.+)\.zip\z/.match(obj.key)
          next unless match

          scanned += 1
          site_id = match[1].to_i
          album_id = match[2].to_i
          cached_version = match[3]
          is_expired = Weby::AlbumZipService.expired_timestamp?(obj.last_modified, max_age: max_age, now: now)

          if expected_versions[[site_id, album_id]] == cached_version && !is_expired
            kept += 1
          else
            begin
              obj.delete unless dry_run
              is_expired ? (expired += 1) : (obsolete += 1)
            rescue StandardError => e
              errors += 1
              warn "[weby:albums:cleanup_stale_zips] failed to delete s3 object for site_id=#{site_id} album_id=#{album_id}: #{e.class}"
            end
          end
        end

        # 2. Prefixo legado anterior à feature 003: up/<site_id>/albums/<album_id>/cache/album_<version>.zip
        bucket.objects(prefix: 'up/').each do |obj|
          match = /\Aup\/(\d+)\/albums\/(\d+)\/cache\/album_(.+)\.zip\z/.match(obj.key)
          next unless match

          scanned += 1
          site_id = match[1].to_i
          album_id = match[2].to_i

          begin
            obj.delete unless dry_run
            obsolete += 1
          rescue StandardError => e
            errors += 1
            warn "[weby:albums:cleanup_stale_zips] failed to delete legacy s3 object for site_id=#{site_id} album_id=#{album_id}: #{e.class}"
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
          is_expired = Weby::AlbumZipService.expired_timestamp?(File.mtime(path), max_age: max_age, now: now)

          if expected_versions[[site_id, album_id]] == cached_version && !is_expired
            kept += 1
          else
            begin
              FileUtils.rm_f(path) unless dry_run
              is_expired ? (expired += 1) : (obsolete += 1)
            rescue StandardError => e
              errors += 1
              warn "[weby:albums:cleanup_stale_zips] failed to delete local zip for site_id=#{site_id} album_id=#{album_id}: #{e.class}"
            end
          end
        end
      end

      puts "[weby:albums:cleanup_stale_zips] scanned=#{scanned} kept=#{kept} obsolete=#{obsolete} expired=#{expired} errors=#{errors}"
    end
  end
end
