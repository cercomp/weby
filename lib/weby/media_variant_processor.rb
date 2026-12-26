require 'open3'
require 'tempfile'

module Weby
  # Handles asynchronous variant generation and optional WebP derivative creation
  # preferring libvips (vipsthumbnail) when installed in the runtime image and
  # falling back cleanly to Paperclip#reprocess! when libvips is unavailable.
  class MediaVariantProcessor
    REPOSITORY_WEBP_STYLES = {
      t: '160x160',
      i: '95x70',
      l: '190x140',
      m: '400x300'
    }.freeze

    ALBUM_PHOTO_WEBP_STYLES = {
      t: '200x200',
      f: '600x450'
    }.freeze

    def self.vips_available?
      return @vips_available unless @vips_available.nil?

      @vips_available = system('which vipsthumbnail > /dev/null 2>&1')
    end

    def self.reset_vips_cache!
      @vips_available = nil
    end

    def self.process!(record, generate_webp: false)
      return false unless record

      case record.class.name
      when 'Repository'
        return false unless record.image?

        record.archive.reprocess!
        generate_webp_derivatives(record, :archive, REPOSITORY_WEBP_STYLES) if generate_webp && vips_available?
        true
      when 'AlbumPhoto'
        record.image.reprocess!
        generate_webp_derivatives(record, :image, ALBUM_PHOTO_WEBP_STYLES) if generate_webp && vips_available?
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

    def self.run_vipsthumbnail(source_path, output_path, size)
      _stdout, stderr, status = Open3.capture3(
        'vipsthumbnail',
        source_path,
        '--size', size,
        '--output', "#{output_path}[Q=80,strip]"
      )
      unless status.success?
        Rails.logger.warn("[MediaVariantProcessor] vipsthumbnail failed: #{stderr.strip}") if defined?(Rails)
      end
      status.success?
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
