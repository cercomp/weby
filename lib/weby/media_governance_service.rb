module Weby
  # Provides media lifecycle governance: recycle-bin retention purging and
  # per-site storage usage reporting across Repository and AlbumPhoto records.
  class MediaGovernanceService
    RECYCLE_BIN_RETENTION_DAYS = 30

    def self.retention_days
      parsed = ENV['MEDIA_TRASH_RETENTION_DAYS'].to_i
      parsed.positive? ? parsed : RECYCLE_BIN_RETENTION_DAYS
    end

    def self.purge_expired_trashed_repositories!(days: retention_days, dry_run: false)
      cutoff = Time.current - days.days
      scope = Repository.unscoped.where('deleted_at IS NOT NULL AND deleted_at < ?', cutoff)
      stats = { cutoff: cutoff, candidates: scope.count, deleted: 0, errors: 0 }
      return stats if dry_run

      scope.find_each do |repo|
        begin
          repo.destroy!
          stats[:deleted] += 1
        rescue StandardError => e
          stats[:errors] += 1
          Rails.logger.warn("[MediaGovernanceService] Failed to purge repository id=#{repo.id}: #{e.class} - #{e.message}") if defined?(Rails) && Rails.logger
        end
      end

      stats
    end

    def self.storage_usage_for_site(site_id)
      repo_scope = Repository.unscoped.where(site_id: site_id)
      repo_bytes = repo_scope.sum(:archive_file_size).to_i
      repo_count = repo_scope.count

      photo_scope = AlbumPhoto.joins(:album).where(albums: { site_id: site_id })
      photo_bytes = photo_scope.sum(:image_file_size).to_i
      photo_count = photo_scope.count

      total_bytes = repo_bytes + photo_bytes
      {
        site_id: site_id.to_i,
        repositories: { count: repo_count, bytes: repo_bytes },
        album_photos: { count: photo_count, bytes: photo_bytes },
        total_bytes: total_bytes,
        total_mb: (total_bytes.to_f / (1024 * 1024)).round(2)
      }
    end
  end
end
