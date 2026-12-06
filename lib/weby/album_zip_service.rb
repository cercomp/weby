require 'zip/zip'
require 'find'

module Weby
  # Coordinates asynchronous generation, Redis lock/status tracking, and
  # S3/local caching of album ZIP archives so web workers never block or proxy
  # heavy ZIP transfers.
  class AlbumZipService
    STATUS_TTL = 24.hours.to_i
    LOCK_TTL = 10.minutes.to_i
    PRESIGNED_URL_TTL = 5.minutes.to_i
    LOCAL_CACHE_DIR = Rails.root.join('tmp', 'album_zips')

    attr_reader :album, :site

    def initialize(album)
      @album = album
      @site = album.site
    end

    def zip_filename
      base = @album.slug.presence || "album_#{@album.id}"
      "#{base.to_s.gsub(/[^a-zA-Z0-9._-]/, '_')}.zip"
    end

    def version
      @version ||= begin
        photo_count = @album.album_photos.count
        max_photo_ts = @album.album_photos.maximum(:updated_at).to_i
        "#{@album.updated_at.to_i}_#{photo_count}_#{max_photo_ts}"
      end
    end

    def self.s3_configured?
      ENV['STORAGE_HOST_ALBUM'].present? || ENV['STORAGE_HOST'].present?
    end

    def self.s3_cache_prefix(site_id, album_id)
      "up/#{site_id}/albums/#{album_id}/cache/"
    end

    def self.s3_cache_key_for(site_id, album_id, target_version)
      "#{s3_cache_prefix(site_id, album_id)}album_#{target_version}.zip"
    end

    def self.local_cache_path_for(site_id, album_id, target_version)
      LOCAL_CACHE_DIR.join("#{site_id}_#{album_id}_#{target_version}.zip")
    end

    def self.build_s3_bucket
      return nil unless s3_configured?

      cfg = if ENV['STORAGE_HOST_ALBUM'].present?
              {
                access_key: ENV['STORAGE_ACCESS_KEY_ALBUM'],
                secret_key: ENV['STORAGE_ACCESS_SECRET_ALBUM'],
                host: ENV['STORAGE_HOST_ALBUM'],
                bucket: ENV['STORAGE_BUCKET_ALBUM']
              }
            else
              {
                access_key: ENV['STORAGE_ACCESS_KEY'],
                secret_key: ENV['STORAGE_ACCESS_SECRET'],
                host: ENV['STORAGE_HOST'],
                bucket: ENV['STORAGE_BUCKET']
              }
            end

      s3 = Aws::S3::Resource.new(
        credentials: Aws::Credentials.new(cfg[:access_key], cfg[:secret_key]),
        region: ENV['STORAGE_REGION'].presence || 'us-east-1',
        endpoint: "https://#{cfg[:host]}",
        force_path_style: !cfg[:host].to_s.include?('aws')
      )
      s3.bucket(cfg[:bucket])
    end

    # Deletes obsolete ZIP caches for an album in S3/Ceph or local disk.
    # When keep_version is nil, removes all cached ZIPs for that album (e.g. on destroy).
    def self.purge_caches_for(site_id:, album_id:, keep_version: nil, bucket: nil, use_s3: s3_configured?)
      return 0 if site_id.blank? || album_id.blank?

      deleted = 0
      if use_s3
        target_bucket = bucket || build_s3_bucket
        return 0 unless target_bucket

        prefix = "#{s3_cache_prefix(site_id, album_id)}album_"
        keep_key = keep_version.present? ? s3_cache_key_for(site_id, album_id, keep_version) : nil

        target_bucket.objects(prefix: prefix).each do |obj|
          next unless obj.key.end_with?('.zip')
          next if keep_key.present? && obj.key == keep_key

          obj.delete
          deleted += 1
        end
      else
        pattern = LOCAL_CACHE_DIR.join("#{site_id}_#{album_id}_*.zip").to_s
        keep_path = keep_version.present? ? local_cache_path_for(site_id, album_id, keep_version).to_s : nil

        Dir.glob(pattern).each do |path|
          next if keep_path.present? && path == keep_path

          FileUtils.rm_f(path)
          deleted += 1
        end
      end

      if deleted.positive?
        Rails.logger.info("[AlbumZipService] Purged #{deleted} obsolete ZIP cache(s) for site_id=#{site_id} album_id=#{album_id}")
      end

      deleted
    rescue StandardError => e
      Rails.logger.warn("[AlbumZipService] Cache cleanup failed for site_id=#{site_id} album_id=#{album_id}: #{e.class} - #{e.message}")
      0
    end

    def s3_configured?
      self.class.s3_configured?
    end

    def s3_cache_key
      self.class.s3_cache_key_for(@site.id, @album.id, version)
    end

    def local_cache_path
      self.class.local_cache_path_for(@site.id, @album.id, version)
    end

    def cleanup_stale_caches!(keep_version: version)
      self.class.purge_caches_for(
        site_id: @site.id,
        album_id: @album.id,
        keep_version: keep_version,
        bucket: (s3_configured? ? s3_bucket : nil),
        use_s3: s3_configured?
      )
    end

    def cleanup_all_caches!
      cleanup_stale_caches!(keep_version: nil)
    end

    def cached_ready?
      if s3_configured?
        s3_bucket.object(s3_cache_key).exists?
      else
        File.size?(local_cache_path).to_i.positive?
      end
    end

    def presigned_download_url
      return nil unless s3_configured?

      disposition = ActionDispatch::Http::ContentDisposition.format(
        disposition: 'attachment',
        filename: zip_filename
      )
      s3_bucket.object(s3_cache_key).presigned_url(
        :get,
        expires_in: PRESIGNED_URL_TTL,
        response_content_disposition: disposition
      )
    end

    def status
      return { status: 'ready' } if cached_ready?

      raw = redis_get(status_redis_key)
      if raw.present?
        parsed = JSON.parse(raw)
        return {
          status: parsed['status'].presence || 'idle',
          error: parsed['error']
        }.compact
      end

      { status: 'idle' }
    rescue JSON::ParserError
      { status: 'idle' }
    end

    def enqueue_if_needed!
      if cached_ready?
        write_status('ready')
        return { status: 'ready', enqueued: false }
      end

      lock_key = lock_redis_key
      if redis_client
        acquired = redis_client.set(lock_key, '1', nx: true, ex: LOCK_TTL)
        unless acquired
          current = status
          current_state = current[:status] == 'idle' ? 'processing' : current[:status]
          return { status: current_state, enqueued: false }
        end
      end

      write_status('processing')
      GenerateAlbumZipJob.perform_later(@album.id, version)
      { status: 'processing', enqueued: true }
    rescue StandardError => e
      redis_del(lock_key)
      Rails.logger.warn("AlbumZipService enqueue failed for album #{@album.id}: #{e.class} - #{e.message}")
      raise
    end

    # Builds the ZIP archive in an isolated temporary directory and persists it
    # to S3 (when configured) or local cache storage.
    def build_zip_for!(expected_version = nil)
      active_version = version
      write_status('processing', target_version: active_version)

      streaming_entries = source_entries
      raise Errno::ENOENT, "No files found for album #{@album.id}" if streaming_entries.empty?

      Dir.mktmpdir("weby_album_#{@album.id}_") do |dir|
        tmp_zip = File.join(dir, zip_filename)
        Zip::ZipFile.open(tmp_zip, Zip::ZipFile::CREATE) do |zipfile|
          write_entries_to_zip(zipfile, streaming_entries)
        end

        persist_zip(tmp_zip)
      end

      cleanup_stale_caches!(keep_version: active_version)
      write_status('ready', target_version: active_version)
      true
    rescue StandardError => e
      write_status('failed', error: e.class.name, ttl: 5.minutes.to_i, target_version: active_version)
      raise
    ensure
      redis_del(lock_redis_key(active_version || version))
      if expected_version.present? && expected_version != (active_version || version)
        redis_del(lock_redis_key(expected_version))
      end
    end

    # Yields [source, entry_path] pairs for every photo file in the album.
    def source_entries
      prefix = "up/#{@site.id}/albums/#{@album.id}/o"
      if s3_configured?
        bucket = s3_bucket
        bucket.objects(prefix: prefix).each_with_object([]) do |obj, list|
          next if obj.key.end_with?('/')

          file = bucket.object(obj.key)
          list << [file, obj.key.gsub(prefix, 'album/')]
        end
      else
        repository = "public/#{prefix}"
        return [] unless File.directory?(repository)

        entries = []
        Find.find(repository) do |path|
          Find.prune if File.basename(path).start_with?('.')
          next if File.directory?(path)

          dest = /#{Regexp.escape(repository)}\/(\w.*)/.match(path)
          entries << [path, "album/#{dest[1]}"] if dest
        end
        entries
      end
    end

    def s3_bucket
      return nil unless s3_configured?

      @s3_bucket ||= self.class.build_s3_bucket
    end

    def write_entries_to_zip(zipfile, entries)
      entries.each do |source, entry_path|
        next if entry_path.blank?

        begin
          if source.is_a?(String)
            zipfile.add(entry_path, source) if File.file?(source)
          else
            zipfile.get_output_stream(entry_path) do |stream|
              stream_s3_object(source, stream)
            end
          end
        rescue Zip::ZipEntryExistsError
          next
        end
      end
    end

    private

    def stream_s3_object(obj, io)
      obj.get do |chunk|
        io.write(chunk)
      end
    end

    def persist_zip(tmp_zip)
      if s3_configured?
        s3_bucket.object(s3_cache_key).upload_file(
          tmp_zip,
          content_type: 'application/zip'
        )
      else
        FileUtils.mkdir_p(LOCAL_CACHE_DIR)
        FileUtils.cp(tmp_zip, local_cache_path)
      end
    end

    def status_redis_key(target_version = version)
      "weby:album_zip:#{@site.id}:#{@album.id}:#{target_version}"
    end

    def lock_redis_key(target_version = version)
      "weby:album_zip_lock:#{@site.id}:#{@album.id}:#{target_version}"
    end

    def write_status(state, error: nil, ttl: STATUS_TTL, target_version: version)
      payload = { status: state, updated_at: Time.current.to_i }
      payload[:error] = error if error.present?
      redis_client&.set(status_redis_key(target_version), payload.to_json, ex: ttl)
    rescue StandardError => e
      Rails.logger.warn("AlbumZipService Redis status write failed: #{e.message}")
    end

    def redis_get(key)
      redis_client&.get(key)
    rescue StandardError => e
      Rails.logger.warn("AlbumZipService Redis read failed: #{e.message}")
      nil
    end

    def redis_del(key)
      redis_client&.del(key)
    rescue StandardError => e
      Rails.logger.warn("AlbumZipService Redis del failed: #{e.message}")
      nil
    end

    def redis_client
      Weby.redis
    end
  end
end
