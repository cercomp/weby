require 'zip/zip'
require 'find'
require 'fileutils'

module Weby
  # Coordinates asynchronous generation and S3/local caching of site backup ZIP
  # archives using the same non-blocking pattern established by AlbumZipService.
  class SiteBackupService
    STATUS_TTL = 24.hours.to_i
    LOCK_TTL = 15.minutes.to_i
    PRESIGNED_URL_TTL = 5.minutes.to_i
    CACHE_PREFIX_ROOT = 'cache/backups/'.freeze
    LOCAL_CACHE_DIR = Rails.root.join('tmp', 'site_backups')

    attr_reader :site, :format_type, :options

    def initialize(site, format_type: 'JSON', options: {})
      @site = site
      @format_type = format_type.to_s.upcase == 'XML' ? 'XML' : 'JSON'
      @options = options.transform_keys(&:to_s)
    end

    def zip_filename
      safe_name = @site.name.to_s.gsub(/[^a-zA-Z0-9._-]/, '_')
      "#{safe_name}_#{@format_type.downcase}.zip"
    end

    def cache_key_id
      flags = %w[pages news events repositories files banners menus themes extensions locales messages]
                .select { |k| @options[k].present? && @options[k].to_s != 'false' }
                .join('_')
      "#{@format_type.downcase}_#{flags.presence || 'empty'}"
    end

    def s3_configured?
      Weby::StorageClient.configured?(:default)
    end

    def s3_cache_key
      "#{CACHE_PREFIX_ROOT}#{@site.id}/#{cache_key_id}_#{zip_filename}"
    end

    def local_cache_path
      LOCAL_CACHE_DIR.join("#{@site.id}_#{cache_key_id}_#{zip_filename}")
    end

    def include_hash
      h = { include: {} }
      h[:include][:pages] = { include: [:i18ns, :related_files] } if flag?('pages')
      h[:include][:own_news] = { include: { i18ns: {}, related_files: {}, own_news_site: { include: :categories } } } if flag?('news')
      h[:include][:events] = { include: [:categories, :i18ns, :related_files] } if flag?('events')
      h[:include][:repositories] = {} if flag?('repositories')
      h[:include][:own_banners] = { include: { own_banner_site: { include: :categories } } } if flag?('banners')
      h[:include][:menus] = { include: :root_menu_items } if flag?('menus')
      h[:include][:skins] = { include: [:styles, :root_components] } if flag?('themes')
      h[:include][:extensions] = {} if flag?('extensions')
      h[:include][:locales] = {} if flag?('locales')
      h[:include][:messages] = {} if flag?('messages')
      h
    end

    def cached_ready?
      if s3_configured?
        bucket = Weby::StorageClient.build_s3_bucket(:default)
        obj = bucket.object(s3_cache_key)
        return false unless obj.exists?

        !AlbumZipService.expired_timestamp?(obj.last_modified)
      else
        return false unless File.size?(local_cache_path).to_i.positive?

        !AlbumZipService.expired_timestamp?(File.mtime(local_cache_path))
      end
    rescue Aws::S3::Errors::NotFound, Aws::S3::Errors::NoSuchKey
      false
    end

    def presigned_download_url
      return nil unless s3_configured?

      disposition = ActionDispatch::Http::ContentDisposition.format(
        disposition: 'attachment',
        filename: zip_filename
      )
      Weby::StorageClient.build_s3_bucket(:default).object(s3_cache_key).presigned_url(
        :get,
        expires_in: PRESIGNED_URL_TTL,
        response_content_disposition: disposition
      )
    end

    def status
      return { status: 'ready' } if cached_ready?

      raw = redis_get(status_redis_key)
      return JSON.parse(raw).symbolize_keys.slice(:status, :error) if raw.present?

      { status: 'idle' }
    rescue JSON::ParserError
      { status: 'idle' }
    end

    def enqueue_if_needed!
      if cached_ready?
        write_status('ready')
        return { status: 'ready', enqueued: false }
      end

      if redis_client
        acquired = redis_client.set(lock_redis_key, '1', nx: true, ex: LOCK_TTL)
        return { status: 'processing', enqueued: false } unless acquired
      end

      write_status('processing')
      GenerateSiteBackupJob.perform_later(@site.id, @format_type, @options)
      { status: 'processing', enqueued: true }
    end

    def build_zip!
      write_status('processing')
      Dir.mktmpdir("weby_backup_#{@site.id}_") do |dir|
        ext = @format_type == 'XML' ? 'xml' : 'json'
        data_file = File.join(dir, "#{@site.name}.#{ext}")
        File.open(data_file, 'wb') do |f|
          f.write(@format_type == 'XML' ? @site.to_xml(include_hash) : @site.to_json(include_hash))
        end

        tmp_zip = File.join(dir, zip_filename)
        Zip::ZipFile.open(tmp_zip, Zip::ZipFile::CREATE) do |zipfile|
          if flag?('repositories') && flag?('files')
            source_entries.each do |source, entry_path|
              next if entry_path.blank?

              begin
                if source.is_a?(String)
                  zipfile.add(entry_path, source) if File.file?(source)
                else
                  zipfile.get_output_stream(entry_path) do |stream|
                    source.get { |chunk| stream.write(chunk) }
                  end
                end
              rescue Zip::ZipEntryExistsError
                next
              end
            end
          end
          zipfile.add(File.basename(data_file), data_file)
        end

        persist_zip(tmp_zip)
      end

      write_status('ready')
      true
    rescue StandardError => e
      write_status('failed', error: e.class.name, ttl: 5.minutes.to_i)
      raise
    ensure
      redis_del(lock_redis_key)
    end

    def source_entries
      if s3_configured?
        bucket = Weby::StorageClient.build_s3_bucket(:default)
        prefix = "up/#{@site.id}/"
        bucket.objects(prefix: prefix).map do |obj|
          [bucket.object(obj.key), obj.key.sub(prefix, 'repository/')]
        end
      else
        repository = "public/up/#{@site.id}"
        return [] unless File.directory?(repository)

        entries = []
        Find.find(repository) do |path|
          Find.prune if File.basename(path).start_with?('.')
          next if File.directory?(path)

          dest = /#{Regexp.escape(repository)}\/(\w.*)/.match(path)
          entries << [path, "repository/#{dest[1]}"] if dest
        end
        entries
      end
    end

    private

    def flag?(key)
      @options[key].present? && @options[key].to_s != 'false'
    end

    def persist_zip(tmp_zip)
      if s3_configured?
        Weby::StorageClient.build_s3_bucket(:default).object(s3_cache_key).upload_file(
          tmp_zip,
          content_type: 'application/zip'
        )
      else
        FileUtils.mkdir_p(LOCAL_CACHE_DIR)
        FileUtils.cp(tmp_zip, local_cache_path)
      end
    end

    def status_redis_key
      "weby:site_backup:#{@site.id}:#{cache_key_id}"
    end

    def lock_redis_key
      "weby:site_backup_lock:#{@site.id}:#{cache_key_id}"
    end

    def write_status(state, error: nil, ttl: STATUS_TTL)
      payload = { status: state, updated_at: Time.current.to_i }
      payload[:error] = error if error.present?
      redis_client&.set(status_redis_key, payload.to_json, ex: ttl)
    rescue StandardError => e
      Rails.logger.warn("[SiteBackupService] Redis status write failed: #{e.message}")
    end

    def redis_get(key)
      redis_client&.get(key)
    rescue StandardError
      nil
    end

    def redis_del(key)
      redis_client&.del(key)
    rescue StandardError
      nil
    end

    def redis_client
      Weby.redis
    end
  end
end
