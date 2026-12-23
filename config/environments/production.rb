Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.cache_classes = true

  # Eager load code on boot. This eager loads most of Rails and
  # your application in memory, allowing both threaded web servers
  # and those relying on copy on write to perform better.
  # Rake tasks automatically ignore this option for performance.
  config.eager_load = true

  # Full error reports are disabled and caching is turned on.
  config.consider_all_requests_local       = false
  config.action_controller.perform_caching = true

  # Enable Rack::Cache to put a simple HTTP cache in front of your application
  # Add `rack-cache` to your Gemfile before enabling this.
  # For large-scale production use, consider using a caching reverse proxy like nginx, varnish or squid.
  # config.action_dispatch.rack_cache = true

  # Ensures that a master key has been made available in either ENV["RAILS_MASTER_KEY"]
  # or in config/master.key. This key is used to decrypt credentials (and other encrypted files).
  # config.require_master_key = true

  # Disable serving static files from the `/public` folder by default since
  # Apache or NGINX already handles this.
  config.public_file_server.enabled = ENV['RAILS_SERVE_STATIC_FILES'].present? || ENV['ASSETS_LOCAL'].to_s == 'true'

  # Compress JavaScripts and CSS.
  config.assets.js_compressor = :terser
  config.assets.css_compressor = :sass
  # Never fall back to runtime asset compilation in production (prevents Puma workers from spawning node/ExecJS).
  config.assets.compile = false

  # `config.assets.precompile` and `config.assets.version` have moved to config/initializers/assets.rb

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  asset_host = proc {|*args| Weby::Assets.asset_host_for(args[0], args[1] || nil) }
  config.action_controller.asset_host = asset_host
  config.action_mailer.asset_host = asset_host

  # Specifies the header that your server uses for sending files.
  # config.action_dispatch.x_sendfile_header = 'X-Sendfile' # for apache
  config.action_dispatch.x_sendfile_header = 'X-Accel-Redirect' # for nginx

  # Store uploaded files on the local file system (see config/storage.yml for options)
  config.active_storage.service = :local

  # Mount Action Cable outside main process or domain
  # config.action_cable.mount_path = nil
  # config.action_cable.url = 'wss://example.com/cable'
  # config.action_cable.allowed_request_origins = [ 'http://example.com', /http:\/\/example.*/ ]

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  # config.force_ssl = true

  if ENV['RAILS_RELATIVE_URL_ROOT'].present?
    config.relative_url_root = ENV['RAILS_RELATIVE_URL_ROOT']
  end

  # Use the lowest log level to ensure availability of diagnostic information
  # when problems arise.
  config.log_level = :info #:debug

  region = ENV['STORAGE_REGION'].presence || 'us-east-1'

  if ENV['STORAGE_BUCKET'].present? && ENV['STORAGE_HOST'].present?
    is_aws = ENV['STORAGE_HOST'].to_s.include?('aws')

    config.paperclip_defaults = {
      storage: :s3,
      s3_protocol: :https,
      s3_permissions: 'private',
      s3_region: region,
      s3_headers: {
        'Cache-Control' => 'public, s-maxage=31536000, maxage=15552000',
        'Expires' => 1.year.from_now.to_formatted_s(:rfc822).to_s
      },
      s3_credentials: {
        bucket: ENV['STORAGE_BUCKET'],
        access_key_id: ENV['STORAGE_ACCESS_KEY'],
        secret_access_key: ENV['STORAGE_ACCESS_SECRET']
      },
      s3_host_alias: is_aws ? "#{ENV['STORAGE_BUCKET']}.s3-#{region}.amazonaws.com" : "#{ENV['STORAGE_HOST']}/#{ENV['STORAGE_BUCKET']}",
      s3_options: {
        endpoint: "https://#{ENV['STORAGE_HOST']}", # for aws-sdk
        force_path_style: !is_aws # for aws-sdk (required for minio)
      }
    }
  end

  assets_bucket = ENV['STORAGE_BUCKET_ASSETS'].presence || ENV['STORAGE_BUCKET']
  assets_host = ENV['STORAGE_HOST_ASSETS'].presence || ENV['STORAGE_HOST']

  if ENV['ASSETS_LOCAL'].to_s == 'true'
    AssetSync.configure do |config|
      config.enabled = false
      config.run_on_precompile = false
    end
  elsif assets_bucket.present? && assets_host.present?
    assets_region = ENV['STORAGE_REGION_ASSETS'].presence || region
    assets_is_aws = assets_host.to_s.include?('aws')

    AssetSync.configure do |config|
      config.fog_provider = 'AWS'
      config.aws_access_key_id = ENV['STORAGE_ACCESS_KEY_ASSETS'].presence || ENV['STORAGE_ACCESS_KEY']
      config.aws_secret_access_key = ENV['STORAGE_ACCESS_SECRET_ASSETS'].presence || ENV['STORAGE_ACCESS_SECRET']
      config.fog_directory = assets_bucket
      config.fog_region = assets_region
      config.fog_host = assets_host
      config.fog_path_style = !assets_is_aws
      config.run_on_precompile = false if ENV['ASSETS_MANUAL_SYNC'].to_s == 'true'
    end
  end

  # Prepend all log lines with the following tags.
  config.log_tags = [ :request_id ]

  # Use a different cache store in production.
  if ENV['REDIS_URL'].present?
    config.cache_store = :redis_cache_store, {
      url: ENV['REDIS_URL'],
      connect_timeout: 2,
      read_timeout: 1,
      write_timeout: 1,
      reconnect_attempts: 2,
      error_handler: -> (method:, returning:, exception:) {
        Rails.logger.warn("RedisCacheStore Error: #{exception} on #{method}")
      }
    }
  else
    config.cache_store = :file_store, Rails.root.join('tmp/cache')
  end

  # Use a real queuing backend for Active Job
  config.active_job.queue_adapter = ENV['REDIS_URL'].present? ? :sidekiq : :async
  # config.active_job.queue_name_prefix = "weby_#{Rails.env}"

  config.action_mailer.perform_caching = false

  # Ignore bad email addresses and do not raise email delivery errors.
  # Set this to true and configure the email server for immediate delivery to raise delivery errors.
  config.action_mailer.raise_delivery_errors = false

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = [I18n.default_locale]

  # Send deprecation notices to registered listeners.
  config.active_support.deprecation = :notify

  # Use default logging formatter so that PID and timestamp are not suppressed.
  config.log_formatter = ::Logger::Formatter.new

  # Use a different logger for distributed setups.
  # require 'syslog/logger'
  # config.logger = ActiveSupport::TaggedLogging.new(Syslog::Logger.new 'app-name')

  if ENV["RAILS_LOG_TO_STDOUT"].present?
    logger           = ActiveSupport::Logger.new(STDOUT)
    logger.formatter = config.log_formatter
    config.logger    = ActiveSupport::TaggedLogging.new(logger)
  else
    config.logger = ActiveSupport::Logger.new(config.paths['log'].first, 1, 500.megabytes)
  end

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false
end
