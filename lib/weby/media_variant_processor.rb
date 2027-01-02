require 'open3'
require 'tempfile'

module Weby
  # Handles asynchronous variant generation and optional WebP derivative creation
  # preferring libvips (vipsthumbnail) when installed in the runtime image and
  # falling back cleanly to Paperclip#reprocess! when libvips is unavailable.
  class MediaVariantProcessor
    REPOSITORY_WEBP_STYLES = {
      t: '320x320#',
      m: '800x600',
      g: '1600x1200'
    }.freeze

    ALBUM_PHOTO_WEBP_STYLES = {
      t: '320x320#',
      f: '1200x900'
    }.freeze

    def self.vips_available?
      return @vips_available unless @vips_available.nil?

      @vips_available = system('which vipsthumbnail > /dev/null 2>&1')
    end

    def self.reset_vips_cache!
      @vips_available = nil
    end

    def self.process!(record, generate_webp: false, reprocess_legacy: false)
      return false unless record

      case record.class.name
      when 'Repository'
        return false unless record.image?

        record.archive.reprocess! if reprocess_legacy
        if generate_webp && vips_available?
          results = generate_webp_derivatives(record, :archive, REPOSITORY_WEBP_STYLES)
          record_webp_derivatives!(record, :archive_data, results.keys) if results.any?
        end
        true
      when 'AlbumPhoto'
        record.image.reprocess! if reprocess_legacy
        if generate_webp && vips_available?
          results = generate_webp_derivatives(record, :image, ALBUM_PHOTO_WEBP_STYLES)
          record_webp_derivatives!(record, :image_data, results.keys) if results.any?
        end
        true
      else
        false
      end
    end

    # Generates WebP derivatives with EXIF stripping via vipsthumbnail
    # without altering or breaking legacy /up/:site_id/... URLs.
    def self.generate_webp_derivatives(record, attachment_name, styles)
      attachment = record.public_send(attachment_name)
      return {} unless attachment.present?

      results = {}
      Dir.mktmpdir('weby_vips_') do |dir|
        source_path = File.join(dir, 'source')
        if attachment.options[:storage] == :s3
          attachment.s3_object(:o).get(response_target: source_path)
        else
          local_path = attachment.path(:o)
          return {} unless local_path.present? && File.file?(local_path)

          FileUtils.cp(local_path, source_path)
        end

        styles.each do |style, size|
          output_path = File.join(dir, "#{style}.webp")
          ok = run_vipsthumbnail(source_path, output_path, size)
          next unless ok && File.size?(output_path).to_i.positive?

          persist_webp(attachment, style, output_path)
          results[style] = output_path
        end
      end

      results
    rescue StandardError => e
      Rails.logger.warn("[MediaVariantProcessor] WebP generation failed for #{record.class}##{record.id}: #{e.class} - #{e.message}")
      {}
    end

    def self.build_vipsthumbnail_cmd(source_path, output_path, size, quality: 80, strip: true)
      size_str = size.to_s
      crop = size_str.end_with?('#')
      clean_size = size_str.delete_suffix('#')

      ext = File.extname(output_path).downcase
      output_opts = []
      output_opts << "Q=#{quality}" if %w[.jpg .jpeg .webp].include?(ext)
      output_opts << 'strip' if strip && %w[.jpg .jpeg .png .webp].include?(ext)
      output_spec = output_opts.any? ? "#{output_path}[#{output_opts.join(',')}]" : output_path

      cmd = ['vipsthumbnail', source_path, '--size', clean_size]
      cmd += ['--crop', 'attention'] if crop
      cmd += ['--output', output_spec]
      cmd
    end

    def self.run_vipsthumbnail(source_path, output_path, size, quality: 80, strip: true)
      _stdout, stderr, status = Open3.capture3(
        *build_vipsthumbnail_cmd(source_path, output_path, size, quality: quality, strip: strip)
      )
      unless status.success?
        Rails.logger.warn("[MediaVariantProcessor] vipsthumbnail failed: #{stderr.strip}") if defined?(Rails)
      end
      status.success?
    end

    # Generates both legacy raster variants (in original extension) and optional
    # WebP derivatives from a local source file using libvips exclusively (zero ImageMagick).
    def self.generate_variants_from_file!(record, attachment_name, source_path, styles: nil, generate_webp: true, bucket: nil)
      return { raster: [], webp: [] } unless record && source_path.present? && File.file?(source_path)
      return { raster: [], webp: [] } unless vips_available?

      target_styles = styles || (record.class.name == 'AlbumPhoto' ? ALBUM_PHOTO_WEBP_STYLES : REPOSITORY_WEBP_STYLES)
      attachment = record.public_send(attachment_name)
      filename = record.class.name == 'AlbumPhoto' ? record.image_file_name : record.archive_file_name
      ext = File.extname(filename.to_s).downcase
      ext = '.jpg' if ext.empty?

      raster_done = []
      webp_done = []

      Dir.mktmpdir('weby_vips_all_') do |dir|
        target_styles.each do |style, size|
          raster_out = File.join(dir, "#{style}#{ext}")
          if run_vipsthumbnail(source_path, raster_out, size) && File.size?(raster_out).to_i.positive?
            persist_variant(record, attachment, style, raster_out, content_type: content_type_for_ext(ext), bucket: bucket)
            raster_done << style
          end

          next unless generate_webp && ext != '.webp'

          webp_out = File.join(dir, "#{style}.webp")
          if run_vipsthumbnail(source_path, webp_out, size) && File.size?(webp_out).to_i.positive?
            persist_variant(record, attachment, style, webp_out, content_type: 'image/webp', force_ext: '.webp', bucket: bucket)
            webp_done << style
          end
        end
      end

      data_col = record.class.name == 'AlbumPhoto' ? :image_data : :archive_data
      record_webp_derivatives!(record, data_col, webp_done) if webp_done.any?

      { raster: raster_done, webp: webp_done }
    rescue StandardError => e
      Rails.logger.warn("[MediaVariantProcessor] Variant generation failed for #{record.class}##{record.id}: #{e.class} - #{e.message}") if defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger
      { raster: [], webp: [] }
    end

    def self.content_type_for_ext(ext)
      case ext.to_s.downcase
      when '.jpg', '.jpeg' then 'image/jpeg'
      when '.png' then 'image/png'
      when '.gif' then 'image/gif'
      when '.webp' then 'image/webp'
      when '.bmp' then 'image/bmp'
      when '.tif', '.tiff' then 'image/tiff'
      else 'application/octet-stream'
      end
    end

    def self.persist_variant(record, attachment, style, output_path, content_type:, force_ext: nil, bucket: nil)
      if bucket || (attachment && attachment.options[:storage] == :s3)
        target_bucket = bucket || attachment.s3_bucket
        base_key = if record.class.name == 'AlbumPhoto'
                     site_id = record.album&.site_id
                     "up/#{site_id.to_i}/albums/#{record.album_id.to_i}/#{style}/#{record.image_file_name}"
                   else
                     "up/#{record.site_id.to_i}/#{style}/#{record.archive_file_name}"
                   end
        final_key = force_ext ? base_key.sub(/\.[^.\/]+\z/, force_ext) : base_key
        target_bucket.object(final_key).upload_file(
          output_path,
          content_type: content_type,
          cache_control: 'public, s-maxage=31536000, maxage=15552000'
        )
      elsif attachment
        dest = attachment.path(style).to_s
        dest = dest.sub(/\.[^.\/]+\z/, force_ext) if force_ext
        FileUtils.mkdir_p(File.dirname(dest))
        FileUtils.cp(output_path, dest)
      end
    end

    def self.record_webp_derivatives!(record, data_column, styles)
      return false unless record.respond_to?(data_column) && record.respond_to?(:update_column)

      current = record.public_send(data_column)
      merged = current.is_a?(Hash) ? current.dup : {}

      if merged['id'].blank? && defined?(Weby::ShrineBridge)
        base = case record.class.name
               when 'Repository' then Weby::ShrineBridge.build_repository_data(record)
               when 'AlbumPhoto' then Weby::ShrineBridge.build_album_photo_data(record)
               else {}
               end
        merged = base.merge(merged) if base.is_a?(Hash) && base.any?
      end

      existing_styles = Array(merged['webp_styles']).map(&:to_s)
      merged['webp_styles'] = (existing_styles | styles.map(&:to_s)).sort
      if defined?(Weby::ShrineBridge::VARIANT_SCHEMA_V2) && (merged['webp_styles'].include?('g') || record.class.name == 'AlbumPhoto')
        merged['variant_schema'] ||= Weby::ShrineBridge::VARIANT_SCHEMA_V2
      end
      record.update_column(data_column, merged)
      true
    rescue StandardError => e
      Rails.logger.warn("[MediaVariantProcessor] Failed to persist webp_styles for #{record.class}##{record.id}: #{e.class} - #{e.message}") if defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger
      false
    end

    def self.persist_webp(attachment, style, output_path)
      if attachment.options[:storage] == :s3
        base_key = attachment.s3_object(style).key
        webp_key = base_key.sub(/\.[^.\/]+\z/, '.webp')
        bucket = attachment.s3_bucket
        bucket.object(webp_key).upload_file(
          output_path,
          content_type: 'image/webp',
          cache_control: 'public, s-maxage=31536000, maxage=15552000'
        )
      else
        dest = attachment.path(style).to_s.sub(/\.[^.\/]+\z/, '.webp')
        FileUtils.mkdir_p(File.dirname(dest))
        FileUtils.cp(output_path, dest)
      end
    end
  end
end
