module Weby
  # Centralized S3/Ceph storage configuration helper to avoid duplicating
  # credentials, endpoint, region, and path-style logic across models and controllers.
  module StorageClient
    DEFAULT_REGION = 'us-east-1'.freeze unless const_defined?(:DEFAULT_REGION)
    DEFAULT_MAX_FILE_SIZE_MB = 20 unless const_defined?(:DEFAULT_MAX_FILE_SIZE_MB)

    module_function

    def default_config
      {
        host: ENV['STORAGE_HOST'],
        bucket: ENV['STORAGE_BUCKET'],
        access_key: ENV['STORAGE_ACCESS_KEY'],
        secret_key: ENV['STORAGE_ACCESS_SECRET'],
        region: ENV['STORAGE_REGION'].presence || DEFAULT_REGION
      }
    end

    def album_config
      if ENV['STORAGE_HOST_ALBUM'].present?
        {
          host: ENV['STORAGE_HOST_ALBUM'],
          bucket: ENV['STORAGE_BUCKET_ALBUM'],
          access_key: ENV['STORAGE_ACCESS_KEY_ALBUM'],
          secret_key: ENV['STORAGE_ACCESS_SECRET_ALBUM'],
          region: ENV['STORAGE_REGION'].presence || DEFAULT_REGION
        }
      else
        default_config
      end
    end

    def config_for(scope = :default)
      scope.to_sym == :album ? album_config : default_config
    end

    def configured?(scope = :default)
      cfg = config_for(scope)
      cfg[:host].present? && cfg[:bucket].present?
    end

    def aws_host?(host)
      host.to_s.include?('aws')
    end

    def host_alias_for(cfg)
      if aws_host?(cfg[:host])
        "#{cfg[:bucket]}.s3-#{cfg[:region]}.amazonaws.com"
      else
        "#{cfg[:host]}/#{cfg[:bucket]}"
      end
    end

    def paperclip_s3_options(scope = :default, headers: nil)
      cfg = config_for(scope)
      return {} unless cfg[:host].present? && cfg[:bucket].present?

      s3_headers = headers || {
        'Cache-Control' => 'public, s-maxage=31536000, maxage=15552000',
        'Expires' => 1.year.from_now.to_fs(:rfc822).to_s
      }

      {
        storage: :s3,
        s3_protocol: :https,
        s3_permissions: 'private',
        s3_region: cfg[:region],
        s3_headers: s3_headers,
        s3_credentials: {
          bucket: cfg[:bucket],
          access_key_id: cfg[:access_key],
          secret_access_key: cfg[:secret_key]
        },
        s3_host_alias: host_alias_for(cfg),
        s3_options: {
          endpoint: "https://#{cfg[:host]}",
          force_path_style: !aws_host?(cfg[:host])
        }
      }
    end

    def build_s3_resource(scope = :default)
      cfg = config_for(scope)
      return nil unless cfg[:host].present? && cfg[:bucket].present?

      Aws::S3::Resource.new(
        credentials: Aws::Credentials.new(cfg[:access_key], cfg[:secret_key]),
        region: cfg[:region],
        endpoint: "https://#{cfg[:host]}",
        force_path_style: !aws_host?(cfg[:host])
      )
    end

    def build_s3_bucket(scope = :default)
      resource = build_s3_resource(scope)
      return nil unless resource

      resource.bucket(config_for(scope)[:bucket])
    end

    def max_file_size_bytes
      raw_mb = begin
        Weby::Settings::Weby.max_file_size if defined?(Weby::Settings::Weby)
      rescue StandardError
        nil
      end
      mb = raw_mb.to_i
      mb = DEFAULT_MAX_FILE_SIZE_MB unless mb.positive?
      mb.megabytes
    end
  end
end
