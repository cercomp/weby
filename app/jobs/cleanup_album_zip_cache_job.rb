# frozen_string_literal: true

class CleanupAlbumZipCacheJob < ApplicationJob
  queue_as :zip_downloads
  retry_on StandardError, wait: :polynomially_longer, attempts: 3

  # Cleans up obsolete cached ZIP archives for a given album (in S3/Ceph or local disk).
  # - If the album still exists and keep_version is not provided, preserves the current version.
  # - If the album was destroyed, removes all cached ZIPs for that (site_id, album_id).
  def perform(site_id, album_id, keep_version = nil)
    return 0 if site_id.blank? || album_id.blank?

    if keep_version.nil?
      album = Album.includes(:site).find_by(id: album_id)
      if album && album.site_id == site_id.to_i
        keep_version = Weby::AlbumZipService.new(album).version
      end
    end

    Weby::AlbumZipService.purge_caches_for(
      site_id: site_id,
      album_id: album_id,
      keep_version: keep_version
    )
  end
end
