require 'securerandom'

module Weby
  # Coordinates browser-to-S3/Ceph direct uploads via short-lived presigned PUT URLs
  # so heavy binary payloads bypass Puma workers. Falls back cleanly to standard
  # multipart form upload when S3 is not configured (e.g. local development).
  class DirectUploadService
    PRESIGN_EXPIRES_IN = 5.minutes.to_i
    MULTIPART_THRESHOLD_BYTES = 5 * 1024 * 1024
    TEMP_PREFIX = 'tmp/uploads'.freeze

    class ValidationError < StandardError; end

    DEFAULT_ALLOWED_CONTENT_TYPES = [
      %r{\Aimage/(png|jpe?g|gif|webp|bmp|tiff|x-icon|vnd\.microsoft\.icon|svg\+xml)\z}i,
      'application/pdf',
      'application/msword',
      'application/vnd.ms-excel',
      'application/vnd.ms-powerpoint',
      %r{\Aapplication/vnd\.openxmlformats-officedocument\..+\z}i,
      %r{\Aapplication/vnd\.oasis\.opendocument\..+\z}i,
      'application/rtf',
      'text/rtf',
      'text/plain',
      'text/csv',
      'text/markdown',
      'text/xml',
      'application/xml',
      'application/json',
      'application/zip',
      'application/x-zip-compressed',
      'application/x-rar-compressed',
      'application/vnd.rar',
      'application/x-7z-compressed',
      'application/gzip',
      'application/x-gzip',
      %r{\Aaudio/(mpeg|mp3|ogg|wav|x-wav|mp4|aac|webm|flac)\z}i,
      %r{\Avideo/(mp4|webm|ogg|quicktime)\z}i
    ].freeze

    DEFAULT_BLOCKED_EXTENSIONS = %w[
      html htm xhtml js mjs cjs php phtml php5 sh bash zsh bat cmd exe msi dll com scr pif jar
    ].freeze

    def self.storage_scope_for(upload_scope)
      upload_scope.to_s == 'album' ? :album : :default
    end

    def self.allowed_content_types_for(upload_scope)
      if upload_scope.to_s == 'album'
        [%r{\Aimage/(png|jpe?g|gif|webp|bmp)\z}i]
      elsif defined?(::Repository::ALLOWED_ARCHIVE_CONTENT_TYPES)
        ::Repository::ALLOWED_ARCHIVE_CONTENT_TYPES
      else
        DEFAULT_ALLOWED_CONTENT_TYPES
      end
    end

    def self.blocked_extensions
      if defined?(::Repository::BLOCKED_ARCHIVE_EXTENSIONS)
        ::Repository::BLOCKED_ARCHIVE_EXTENSIONS
      else
        DEFAULT_BLOCKED_EXTENSIONS
      end
    end

    def self.max_bytes_for(max_bytes = nil)
      return max_bytes.to_i if max_bytes.to_i.positive?
      return Weby::StorageClient.max_file_size_bytes if defined?(Weby::StorageClient)

      20 * 1024 * 1024
    end

    def self.sanitize_filename(filename)
      base = File.basename(filename.to_s.strip)
      cleaned = base.gsub(/[^a-zA-Z0-9._-]/, '_').gsub(/\A_+/, '')
      cleaned = 'upload.bin' if cleaned.empty?
      cleaned[0, 180]
    end

    def self.validate_metadata!(filename:, content_type:, byte_size:, upload_scope: :repository, max_bytes: nil)
      clean_name = sanitize_filename(filename)
      raise ValidationError, 'Nome do arquivo inválido.' if filename.to_s.strip.empty?

      ext = File.extname(clean_name).delete_prefix('.').downcase
      if blocked_extensions.include?(ext)
        raise ValidationError, "Extensão de arquivo não permitida (.#{ext})."
      end

      size = byte_size.to_i
      raise ValidationError, 'Tamanho do arquivo inválido.' unless size.positive?

      limit = max_bytes_for(max_bytes)
      if size > limit
        limit_mb = (limit.to_f / (1024 * 1024)).round(1)
        raise ValidationError, "Arquivo excede o limite máximo permitido (#{limit_mb} MB)."
      end

      ct = content_type.to_s.strip
      allowed = allowed_content_types_for(upload_scope).any? do |matcher|
        matcher.is_a?(Regexp) ? matcher.match?(ct) : matcher == ct.downcase
      end
      raise ValidationError, "Tipo de arquivo não permitido (#{ct.presence || 'desconhecido'})." unless allowed

      clean_name
    end

    def self.staging_key(site_id:, upload_scope:, filename:, token: SecureRandom.uuid)
      scope_segment = upload_scope.to_s == 'album' ? 'album' : 'repository'
      "#{TEMP_PREFIX}/#{site_id.to_i}/#{scope_segment}/#{token}/#{sanitize_filename(filename)}"
    end

    def self.valid_staging_key_for_site?(key, site_id)
      prefix = "#{TEMP_PREFIX}/#{site_id.to_i}/"
      key_str = key.to_s
      key_str.start_with?(prefix) && !key_str.include?('..')
    end

    def self.presign(site_id:, filename:, content_type:, byte_size:, upload_scope: :repository, max_bytes: nil, bucket: nil)
      clean_name = validate_metadata!(
        filename: filename,
        content_type: content_type,
        byte_size: byte_size,
        upload_scope: upload_scope,
        max_bytes: max_bytes
      )

      storage_scope = storage_scope_for(upload_scope)
      target_bucket = bucket || (defined?(Weby::StorageClient) ? Weby::StorageClient.build_s3_bucket(storage_scope) : nil)

      unless target_bucket
        return {
          mode: 'fallback_form',
          reason: 's3_not_configured',
          max_bytes: max_bytes_for(max_bytes)
        }
      end

      key = staging_key(site_id: site_id, upload_scope: upload_scope, filename: clean_name)
      obj = target_bucket.object(key)
      upload_url = obj.presigned_url(
        :put,
        expires_in: PRESIGN_EXPIRES_IN,
        content_type: content_type.to_s.strip
      )

      {
        mode: 's3_direct',
        method: 'PUT',
        upload_url: upload_url,
        key: key,
        filename: clean_name,
        content_type: content_type.to_s.strip,
        headers: {
          'Content-Type' => content_type.to_s.strip
        },
        expires_in: PRESIGN_EXPIRES_IN,
        multipart_recommended: byte_size.to_i > MULTIPART_THRESHOLD_BYTES
      }
    end

    def self.verify_uploaded_object(site_id:, key:, upload_scope: :repository, max_bytes: nil, bucket: nil)
      raise ValidationError, 'Chave de upload inválida para este site.' unless valid_staging_key_for_site?(key, site_id)

      storage_scope = storage_scope_for(upload_scope)
      target_bucket = bucket || (defined?(Weby::StorageClient) ? Weby::StorageClient.build_s3_bucket(storage_scope) : nil)
      raise ValidationError, 'Storage S3 não configurado.' unless target_bucket

      obj = target_bucket.object(key)
      head = begin
        obj.head
      rescue StandardError => e
        if defined?(Aws::S3::Errors::NotFound) && (e.is_a?(Aws::S3::Errors::NotFound) || e.is_a?(Aws::S3::Errors::NoSuchKey))
          raise ValidationError, 'Objeto não encontrado no storage S3.'
        end
        raise
      end

      size = head.content_length.to_i
      limit = max_bytes_for(max_bytes)

      if size <= 0 || size > limit
        raise ValidationError, "Tamanho do objeto enviado inválido (#{size} bytes)."
      end

      {
        key: key,
        byte_size: size,
        content_type: head.content_type.to_s,
        etag: head.etag.to_s.delete('"')
      }
    end

    def self.create_multipart(site_id:, filename:, content_type:, byte_size:, upload_scope: :repository, max_bytes: nil, part_size: MULTIPART_THRESHOLD_BYTES, bucket: nil)
      clean_name = validate_metadata!(
        filename: filename,
        content_type: content_type,
        byte_size: byte_size,
        upload_scope: upload_scope,
        max_bytes: max_bytes
      )

      storage_scope = storage_scope_for(upload_scope)
      target_bucket = bucket || (defined?(Weby::StorageClient) ? Weby::StorageClient.build_s3_bucket(storage_scope) : nil)
      return { mode: 'fallback_form', reason: 's3_not_configured' } unless target_bucket

      key = staging_key(site_id: site_id, upload_scope: upload_scope, filename: clean_name)
      obj = target_bucket.object(key)
      mp = obj.initiate_multipart_upload(content_type: content_type.to_s.strip)
      effective_part_size = [part_size.to_i, MULTIPART_THRESHOLD_BYTES].max
      parts_count = (byte_size.to_f / effective_part_size).ceil

      parts = (1..parts_count).map do |part_number|
        {
          part_number: part_number,
          upload_url: obj.presigned_url(
            :upload_part,
            upload_id: mp.id,
            part_number: part_number,
            expires_in: PRESIGN_EXPIRES_IN
          )
        }
      end

      {
        mode: 's3_multipart',
        key: key,
        upload_id: mp.id,
        part_size: effective_part_size,
        parts: parts,
        expires_in: PRESIGN_EXPIRES_IN
      }
    end

    def self.complete_multipart(site_id:, key:, upload_id:, parts:, upload_scope: :repository, bucket: nil)
      raise ValidationError, 'Chave de upload inválida para este site.' unless valid_staging_key_for_site?(key, site_id)
      raise ValidationError, 'upload_id ausente.' if upload_id.to_s.strip.empty?
      raise ValidationError, 'Lista de partes vazia.' unless parts.is_a?(Array) && parts.any?

      storage_scope = storage_scope_for(upload_scope)
      target_bucket = bucket || (defined?(Weby::StorageClient) ? Weby::StorageClient.build_s3_bucket(storage_scope) : nil)
      raise ValidationError, 'Storage S3 não configurado.' unless target_bucket

      formatted_parts = parts.map do |p|
        pn = (p[:part_number] || p['part_number']).to_i
        etag = (p[:etag] || p['etag']).to_s
        { part_number: pn, etag: etag }
      end.sort_by { |p| p[:part_number] }

      obj = target_bucket.object(key)
      obj.client.complete_multipart_upload(
        bucket: target_bucket.name,
        key: key,
        upload_id: upload_id,
        multipart_upload: { parts: formatted_parts }
      )

      verify_uploaded_object(site_id: site_id, key: key, upload_scope: upload_scope, bucket: target_bucket)
    end

    def self.cors_policy(allowed_origins:)
      {
        CORSRules: [
          {
            AllowedOrigins: Array(allowed_origins),
            AllowedMethods: %w[PUT GET HEAD],
            AllowedHeaders: %w[Content-Type Content-Length Content-MD5],
            ExposeHeaders: %w[ETag],
            MaxAgeSeconds: 3600
          }
        ]
      }
    end
  end
end
