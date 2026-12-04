module Weby
  # Coordinates Redis-buffered view increments, live pending-count lookups,
  # and periodic synchronization into PostgreSQL view_count columns.
  class ViewsSyncService
    SYNC_LOCK_KEY = 'weby:views:sync_scheduled'.freeze
    SYNC_INTERVAL_SECONDS = 5.minutes.to_i

    MODELS = {
      'weby:views:sites' => -> { Site },
      'weby:views:pages' => -> { Page },
      'weby:views:albums' => -> { Album },
      'weby:views:album_photos' => -> { AlbumPhoto },
      'weby:views:news' => -> { defined?(Journal::News) ? Journal::News : nil },
      'weby:views:events' => -> { defined?(Calendar::Event) ? Calendar::Event : nil }
    }.freeze

    def self.pending_counts(redis_key, ids)
      redis = Weby.redis
      return {} if redis.nil? || ids.blank?

      string_ids = ids.map(&:to_s)
      values = redis.hmget(redis_key, *string_ids)
      ids.each_with_index.each_with_object({}) do |(id, idx), map|
        map[id] = values[idx].to_i
      end
    rescue StandardError => e
      Rails.logger.warn("ViewsSyncService.pending_counts error: #{e.message}")
      {}
    end

    def self.increment_photo_view!(album_photo)
      redis = Weby.redis
      if redis
        begin
          pending = redis.hincrby('weby:views:album_photos', album_photo.id.to_s, 1).to_i
          schedule_periodic_sync!
          return album_photo.view_count.to_i + pending
        rescue StandardError => e
          Rails.logger.warn("ViewsSyncService Redis increment error: #{e.message}. Falling back to DB.")
        end
      end

      AlbumPhoto.increment_counter(:view_count, album_photo.id)
      album_photo.reload.view_count.to_i
    end

    def self.schedule_periodic_sync!
      redis = Weby.redis
      return unless redis
      return unless Rails.application.config.active_job.queue_adapter == :sidekiq

      if redis.set(SYNC_LOCK_KEY, '1', nx: true, ex: SYNC_INTERVAL_SECONDS)
        SyncViewsJob.perform_later
      end
    rescue StandardError => e
      Rails.logger.warn("ViewsSyncService schedule error: #{e.message}")
    end

    def self.sync_all!
      redis = Weby.redis
      return {} unless redis

      results = {}
      MODELS.each do |redis_key, resolver|
        model_class = resolver.call
        next unless model_class

        synced = sync_model(redis, redis_key, model_class)
        results[model_class.name] = synced if synced.positive?
      end
      results
    end

    def self.sync_model(redis, redis_key, model_class)
      views = redis.hgetall(redis_key)
      return 0 if views.blank?

      synced = 0
      views.each do |id, count|
        val = count.to_i
        next if val <= 0

        redis.hincrby(redis_key, id.to_s, -val)
        model_class.where(id: id).update_all("view_count = COALESCE(view_count, 0) + #{val}")
        synced += val
      end

      redis.hgetall(redis_key).each do |id, count|
        redis.hdel(redis_key, id) if count.to_i <= 0
      end

      synced
    end
    private_class_method :sync_model
  end
end
