require 'fileutils'
require 'tmpdir'

module Weby
  # Promotes browser-to-S3 direct uploads from temporary staging (tmp/uploads/...)
  # to Weby's canonical /up/:site_id/... prefix without streaming binary payloads
  # through Puma. Runs optional ClamAV + magic-bytes verification and libvips
  # variant generation asynchronously inside Sidekiq.
  module DirectUploadPromoter
    CACHE_CONTROL_HEADER = 'public, s-maxage=31536000, maxage=15552000'.freeze

    class PromotionError < StandardError; end

    module_function

    def attach_repository!(repository, key:, site_id:, increment_filename: false, bucket: nil)
      verified = Weby::DirectUploadService.verify_uploaded_object(
        site_id: site_id,
        key: key,
        upload_scope: :repository,
        max_bytes: repository.max_file_size_bytes,
        bucket: bucket
      )

      filename = Weby::DirectUploadService.sanitize_filename(File.basename(key.to_s))
      Weby::DirectUploadService.validate_metadata!(
        filename: filename,
        content_type: verified[:content_type],
        byte_size: verified[:byte_size],
        upload_scope: :repository,
        max_bytes: repository.max_file_size_bytes
      )

      repository.direct_upload_key = key
      repository.archive_file_name = filename
      repository.increment_filename if increment_filename
      repository.archive_content_type = verified[:content_type]
      repository.archive_file_size = verified[:byte_size]
      repository.archive_updated_at = Time.current

      shrine_data = Weby::ShrineBridge.build_repository_data(repository)
      shrine_data['staging_key'] = key
      shrine_data['status'] = antivirus_enabled? ? 'quarantined' : 'promoting'
      shrine_data['variant_schema'] = Weby::ShrineBridge::VARIANT_SCHEMA_V2
      repository.archive_data = shrine_data if repository.respond_to?(:archive_data=)

      # When ClamAV is not enabled, perform an instant S3 server-side copy (0 bytes
      # through Puma) so the :o URL is immediately readable while Sidekiq generates variants.
      unless antivirus_enabled?
        target_bucket = bucket || (defined?(Weby::StorageClient) ? Weby::StorageClient.build_s3_bucket(:default) : nil)
        if target_bucket
          dest_key = canonical_key_for(repository)
          server_side_copy!(target_bucket, key, dest_key, verified[:content_type])
        end
      end

      verified
    end

    def attach_album_photo!(album_photo, key:, site_id:, bucket: nil)
      max_bytes = album_photo.get_current_file_size_limit
      verified = Weby::DirectUploadService.verify_uploaded_object(
        site_id: site_id,
        key: key,
        upload_scope: :album,
        max_bytes: max_bytes,
        bucket: bucket
      )

      filename = Weby::DirectUploadService.sanitize_filename(File.basename(key.to_s))
      Weby::DirectUploadService.validate_metadata!(
        filename: filename,
        content_type: verified[:content_type],
        byte_size: verified[:byte_size],
        upload_scope: :album,
        max_bytes: max_bytes
      )

      album_photo.direct_upload_key = key
      album_photo.image_file_name = filename
      album_photo.image_content_type = verified[:content_type]
      album_photo.image_file_size = verified[:byte_size]
      album_photo.image_updated_at = Time.current

      shrine_data = Weby::ShrineBridge.build_album_photo_data(album_photo)
      shrine_data['staging_key'] = key
      shrine_data['status'] = antivirus_enabled? ? 'quarantined' : 'promoting'
      shrine_data['variant_schema'] = Weby::ShrineBridge::VARIANT_SCHEMA_V2
      album_photo.image_data = shrine_data if album_photo.respond_to?(:image_data=)

      unless antivirus_enabled?
        target_bucket = bucket || (defined?(Weby::StorageClient) ? Weby::StorageClient.build_s3_bucket(:album) : nil)
        if target_bucket
          dest_key = canonical_key_for(album_photo)
          server_side_copy!(target_bucket, key, dest_key, verified[:content_type])
        end
      end

      verified
    end

    def promote!(record, staging_key:, generate_webp: true, bucket: nil)
      return { status: :skipped, reason: 'missing_record' } unless record

      is_album = record.class.name == 'AlbumPhoto'
      site_id = is_album ? record.album&.site_id : record.site_id
      raise PromotionError, 'Chave de staging inválida para este site.' unless Weby::DirectUploadService.valid_staging_key_for_site?(staging_key, site_id)

      scope = is_album ? :album : :default
      target_bucket = bucket || (defined?(Weby::StorageClient) ? Weby::StorageClient.build_s3_bucket(scope) : nil)
      raise PromotionError, 'Storage S3 não configurado.' unless target_bucket

      dest_key = canonical_key_for(record)
      data_col = is_album ? :image_data : :archive_data
      filename = is_album ? record.image_file_name : record.archive_file_name
      content_type = is_album ? record.image_content_type : record.archive_content_type
      attachment_name = is_album ? :image : :archive

      Dir.mktmpdir('weby_promote_') do |dir|
        local_path = File.join(dir, Weby::DirectUploadService.sanitize_filename(filename))
        source_key = object_exists?(target_bucket, staging_key) ? staging_key : dest_key
        target_bucket.object(source_key).get(response_target: local_path)

        # 1. Magic-bytes check on real file bytes
        if dangerous_magic_bytes?(local_path, filename)
          cleanup_rejected_upload!(target_bucket, staging_key, dest_key, record, data_col, 'rejected_magic_bytes')
          return { status: :rejected, reason: 'dangerous_magic_bytes' }
        end

        # 2. Optional ClamAV malware scan before promotion
        if antivirus_enabled?
          scan = Weby::AntivirusScanner.scan_file(local_path)
          if scan[:status] == :infected
            Rails.logger.error("[DirectUploadPromoter] INFECTED upload blocked #{record.class}##{record.id} detail=#{scan[:detail]}") if defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger
            cleanup_rejected_upload!(target_bucket, staging_key, dest_key, record, data_col, 'infected')
            return { status: :infected, detail: scan[:detail] }
          end
        end

        # 3. Promote to canonical /up/:site_id/... if not already copied
        unless object_exists?(target_bucket, dest_key)
          server_side_copy!(target_bucket, staging_key, dest_key, content_type)
        end

        # 4. Generate all raster + WebP variants via libvips (zero ImageMagick)
        variants = { raster: [], webp: [] }
        should_generate_variants = is_album || (record.respond_to?(:image?) && record.image?)
        if should_generate_variants
          if Weby::MediaVariantProcessor.vips_available?
            variants = Weby::MediaVariantProcessor.generate_variants_from_file!(
              record,
              attachment_name,
              local_path,
              generate_webp: generate_webp,
              bucket: target_bucket
            )
          else
            record.public_send(attachment_name).reprocess!
          end
        end

        # 5. Cleanup temporary staging object and mark record promoted
        delete_object_safely(target_bucket, staging_key)
        update_record_status!(record, data_col, 'promoted')

        { status: :promoted, key: dest_key, variants: variants }
      end
    end

    def canonical_key_for(record)
      if record.class.name == 'AlbumPhoto'
        site_id = record.album&.site_id
        "up/#{Weby::ShrineBridge.album_photo_storage_id(site_id: site_id, album_id: record.album_id, filename: record.image_file_name, style: :o)}"
      else
        "up/#{Weby::ShrineBridge.repository_storage_id(site_id: record.site_id, filename: record.archive_file_name, style: :o)}"
      end
    end

    def antivirus_enabled?
      defined?(Weby::AntivirusScanner) && Weby::AntivirusScanner.available?
    end

    def dangerous_magic_bytes?(local_path, filename)
      return false unless defined?(Marcel::MimeType) && File.file?(local_path)

      detected = File.open(local_path, 'rb') { |io| Marcel::MimeType.for(io, name: filename) }
      blocked = defined?(::Repository::BLOCKED_DETECTED_CONTENT_TYPES) ? ::Repository::BLOCKED_DETECTED_CONTENT_TYPES : %w[
        text/html application/xhtml+xml application/javascript text/javascript
        application/x-sh application/x-shellscript application/x-php
        application/x-msdownload application/x-dosexec application/x-executable
        application/x-mach-binary application/x-elf
      ]
      blocked.include?(detected)
    rescue StandardError
      false
    end

    def server_side_copy!(bucket, source_key, dest_key, content_type)
      bucket.object(dest_key).copy_from(
        copy_source: "#{bucket.name}/#{source_key}",
        metadata_directive: 'REPLACE',
        content_type: content_type.to_s.presence || 'application/octet-stream',
        cache_control: CACHE_CONTROL_HEADER
      )
    end

    def object_exists?(bucket, key)
      bucket.object(key).exists?
    rescue StandardError
      false
    end

    def delete_object_safely(bucket, key)
      return if key.blank?

      bucket.object(key).delete
    rescue StandardError => e
      Rails.logger.warn("[DirectUploadPromoter] Failed to delete staging key=#{key}: #{e.class} - #{e.message}") if defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger
    end

    def cleanup_rejected_upload!(bucket, staging_key, dest_key, record, data_col, status)
      delete_object_safely(bucket, staging_key)
      delete_object_safely(bucket, dest_key) if object_exists?(bucket, dest_key)
      update_record_status!(record, data_col, status)
    end

    def update_record_status!(record, data_col, status)
      return unless record.respond_to?(data_col) && record.respond_to?(:update_column)

      current = record.public_send(data_col)
      updated = current.is_a?(Hash) ? current.dup : {}
      updated['status'] = status
      updated.delete('staging_key') if status == 'promoted'
      record.update_column(data_col, updated)
    rescue StandardError => e
      Rails.logger.warn("[DirectUploadPromoter] Failed to update #{data_col} for #{record.class}##{record.id}: #{e.class} - #{e.message}") if defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger
    end
  end
end
