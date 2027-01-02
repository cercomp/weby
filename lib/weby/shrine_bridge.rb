module Weby
  # Deterministic Shrine-compatible metadata and URL resolver matching Weby's
  # legacy /up/:site_id/... layout so backfill requires zero S3 re-uploads and
  # supports seamless zero-downtime dual-read with Paperclip.
  module ShrineBridge
    VARIANT_SCHEMA_V2 = 'v2'.freeze
    LEGACY_STYLE_ALIASES = {
      'i' => 't',
      'l' => 'm'
    }.freeze

    module_function

    def resolve_style(data, style)
      requested = style.to_s.presence || 'o'
      if data.is_a?(Hash) && data['variant_schema'] == VARIANT_SCHEMA_V2
        return LEGACY_STYLE_ALIASES.fetch(requested, requested)
      end
      requested
    end

    def repository_storage_id(site_id:, filename:, style: :o)
      "#{site_id.to_i}/#{style}/#{filename}"
    end

    def album_photo_storage_id(site_id:, album_id:, filename:, style: :o)
      "#{site_id.to_i}/albums/#{album_id.to_i}/#{style}/#{filename}"
    end

    def build_repository_data(repo)
      return {} if repo.archive_file_name.blank?

      {
        'id' => repository_storage_id(site_id: repo.site_id, filename: repo.archive_file_name, style: :o),
        'storage' => 'store',
        'metadata' => {
          'filename' => repo.archive_file_name,
          'size' => repo.archive_file_size.to_i,
          'mime_type' => repo.archive_content_type.to_s
        }
      }
    end

    def build_album_photo_data(photo)
      return {} if photo.image_file_name.blank?

      site_id = photo.album&.site_id
      return {} if site_id.blank?

      {
        'id' => album_photo_storage_id(site_id: site_id, album_id: photo.album_id, filename: photo.image_file_name, style: :o),
        'storage' => 'album_store',
        'metadata' => {
          'filename' => photo.image_file_name,
          'size' => photo.image_file_size.to_i,
          'mime_type' => photo.image_content_type.to_s
        }
      }
    end

    def url_for(data, style: :o, scope: :default)
      return nil unless data.is_a?(Hash) && data['id'].present?

      effective_style = resolve_style(data, style)
      key = data['id'].to_s.sub(%r{/o/}, "/#{effective_style}/")
      if defined?(Weby::StorageClient) && Weby::StorageClient.configured?(scope)
        cfg = Weby::StorageClient.config_for(scope)
        host_alias = Weby::StorageClient.host_alias_for(cfg)
        "https://#{host_alias}/up/#{key}"
      else
        "/up/#{key}"
      end
    end

    def backfill_repository!(repo)
      return false unless repo.respond_to?(:archive_data)
      return false if repo.archive_data.is_a?(Hash) && repo.archive_data['id'].present?

      data = build_repository_data(repo)
      return false if data.empty?

      merged = repo.archive_data.is_a?(Hash) ? repo.archive_data.merge(data) : data
      repo.update_column(:archive_data, merged)
      true
    end

    def backfill_album_photo!(photo)
      return false unless photo.respond_to?(:image_data)
      return false if photo.image_data.is_a?(Hash) && photo.image_data['id'].present?

      data = build_album_photo_data(photo)
      return false if data.empty?

      merged = photo.image_data.is_a?(Hash) ? photo.image_data.merge(data) : data
      photo.update_column(:image_data, merged)
      true
    end
  end
end
