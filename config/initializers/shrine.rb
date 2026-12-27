# Configures Shrine for deterministic S3/Ceph keys matching Weby's legacy
# /up/:site_id/... layout (zero-downtime dual-read with Paperclip).
# Loads cleanly only when the `shrine` gem is installed in the bundle.
begin
  require 'shrine'
  require 'shrine/storage/file_system'
  require 'shrine/storage/s3'
  require_relative 'storage_client'

  s3_client_opts = lambda do |scope|
    cfg = Weby::StorageClient.config_for(scope)
    {
      bucket: cfg[:bucket],
      access_key_id: cfg[:access_key],
      secret_access_key: cfg[:secret_key],
      region: cfg[:region],
      endpoint: "https://#{cfg[:host]}",
      force_path_style: !Weby::StorageClient.aws_host?(cfg[:host])
    }
  end

  Shrine.storages = {
    cache: Weby::StorageClient.configured?(:default) ?
      Shrine::Storage::S3.new(prefix: 'tmp/uploads', **s3_client_opts.call(:default)) :
      Shrine::Storage::FileSystem.new('public', prefix: 'up/cache'),
    store: Weby::StorageClient.configured?(:default) ?
      Shrine::Storage::S3.new(prefix: 'up', **s3_client_opts.call(:default)) :
      Shrine::Storage::FileSystem.new('public', prefix: 'up'),
    album_store: Weby::StorageClient.configured?(:album) ?
      Shrine::Storage::S3.new(prefix: 'up', **s3_client_opts.call(:album)) :
      Shrine::Storage::FileSystem.new('public', prefix: 'up')
  }

  Shrine.plugin :activerecord
  Shrine.plugin :cached_attachment_data
  Shrine.plugin :restore_cached_data
  Shrine.plugin :determine_mime_type, analyzer: :marcel
  Shrine.plugin :validation_helpers
  Shrine.plugin :derivatives
  Shrine.plugin :pretty_location
rescue LoadError
  # Shrine gem not yet bundled in the current container image; dual-read helpers
  # continue serving legacy Paperclip URLs safely until bundle install runs.
  Rails.logger.info('[Shrine] Gem not yet installed; running in dual-read fallback mode.') if defined?(Rails) && Rails.logger
end
