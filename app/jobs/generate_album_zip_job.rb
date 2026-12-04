class GenerateAlbumZipJob < ApplicationJob
  queue_as :zip_downloads
  retry_on StandardError, wait: :polynomially_longer, attempts: 3

  def perform(album_id, expected_version = nil)
    album = Album.includes(:site).find_by(id: album_id)
    return if album.nil? || album.site.nil?

    Weby::AlbumZipService.new(album).build_zip_for!(expected_version)
  end
end
