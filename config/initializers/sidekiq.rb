if defined?(Sidekiq) && ENV['REDIS_URL'].present?
  redis_config = {
    url: ENV['REDIS_URL'],
    network_timeout: 5
  }

  Sidekiq.configure_server do |config|
    config.redis = redis_config
    config.on(:startup) do
      Weby::AlbumZipService.schedule_expired_cleanup! if defined?(Weby::AlbumZipService)
    end
  end

  Sidekiq.configure_client do |config|
    config.redis = redis_config
  end
end
