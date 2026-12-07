# frozen_string_literal: true

class PurgeExpiredAlbumZipCachesJob < ApplicationJob
  queue_as :zip_downloads
  retry_on StandardError, wait: :polynomially_longer, attempts: 3

  # Periodically removes cached album ZIP archives older than ALBUM_ZIP_CACHE_TTL_DAYS (default: 1 day)
  # from S3/MinIO/Ceph (under cache/albums/) or local disk (tmp/album_zips/).
  def perform
    Weby::AlbumZipService.purge_expired_caches!
  end
end
