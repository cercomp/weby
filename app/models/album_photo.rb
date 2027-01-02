class AlbumPhoto < ApplicationRecord
  attach_options = {
    styles: {
      o: "original",
      t: "320x320#",
      f: "1200x900"
    },
    original_style: :o,
    path: proc {
      Rails.env.production? ?
        '/up/:site_id/albums/:album_id/:style/:basename.:extension'
        : ':rails_root/public:url'
    },
    url: Rails.env.production? ? ':s3_alias_url' : '/up/:site_id/albums/:album_id/:style/:basename.:extension',
    convert_options: {
      t: "-quality 80 -strip",
      f: "-quality 80 -strip"
    }
  }

  if ENV['STORAGE_HOST_ALBUM'].present?
    attach_options.merge!(Weby::StorageClient.paperclip_s3_options(:album))
  end

  has_attached_file :image, attach_options

  attr_accessor :direct_upload_key

  def direct_upload?
    direct_upload_key.present?
  end

  # Correto: AlbumPhoto faz parte da coleção album_photos
  belongs_to :album, inverse_of: :album_photos
  belongs_to :user
  has_one :site, through: :album

  # Ordem: valida duplicidade → só depois define posição
  before_validation :check_duplicate_filename, on: :create
  before_create     :set_position
  before_create     :mark_variant_schema_v2

  after_save    :refresh_photos_count
  after_destroy :refresh_photos_count
  after_commit  :enqueue_album_zip_cache_cleanup, on: %i[create update destroy]
  after_commit  :enqueue_media_variants_job, on: %i[create update]

  scope :cover, -> { where is_cover: true }

  validates_attachment_size :image, less_than: proc { |item| item.get_current_file_size_limit }, unless: :direct_upload?
  validates_attachment_presence :image,
    message: I18n.t('activerecord.errors.messages.attachment_presence'),
    on: :create,
    unless: :direct_upload?
  validates_attachment_content_type :image, content_type: /\Aimage\/.*\z/, unless: :direct_upload?
  validate :validate_direct_upload_metadata, if: :direct_upload?

  validates :slug, uniqueness: { scope: :album_id, allow_blank: true }

  # ================= PUBLIC =================

  def parent
    album
  end

  # Dual-read URL helper: prefers Shrine image_data when backfilled and falls
  # back transparently to legacy Paperclip URLs.
  def image_url(style = :o)
    if respond_to?(:image_data) && image_data.is_a?(Hash) && image_data['id'].present?
      return Weby::ShrineBridge.url_for(image_data, style: style, scope: :album)
    end
    image.url(style)
  end

  def webp_available_for?(style)
    return false if style.blank? || style.to_sym == :o
    return false unless respond_to?(:image_data) && image_data.is_a?(Hash)

    Array(image_data['webp_styles']).include?(style.to_s)
  end

  def make_cover!
    AlbumPhoto.transaction do
      album.album_photos.update_all(is_cover: false)
      update!(is_cover: true)
    end
  end

  def generate_slug
    return unless slug.blank?

    key = "#{image_file_name.to_s.parameterize}#{Time.current.to_i.to_s.last(6)}#{rand(255)}"
    self.slug = Digest::MD5.hexdigest(key).last(24)
  end

  def set_position
    self.position ||= album.album_photos.maximum(:position).to_i + 1
  end

  def prev_photo
    pos = position.to_i
    album.album_photos.where('position < ? OR (position = ? AND id < ?)', pos, pos, id).order(position: :desc, id: :desc).first
  end

  def next_photo
    pos = position.to_i
    album.album_photos.where('position > ? OR (position = ? AND id > ?)', pos, pos, id).order(position: :asc, id: :asc).first
  end

  def get_current_file_size_limit
    if album&.site
      ext = album.site.extensions.find_by(name: 'gallery')
      return 1.megabyte if ext&.limit_photo_size.to_i == 1
    end

    Weby::StorageClient.max_file_size_bytes
  end

  # ================= PRIVATE =================

  private

  def mark_variant_schema_v2
    return unless respond_to?(:image_data) && respond_to?(:image_data=)

    current = image_data.is_a?(Hash) ? image_data.dup : {}
    current['variant_schema'] ||= Weby::ShrineBridge::VARIANT_SCHEMA_V2
    self.image_data = current
  end

  def check_duplicate_filename
    return unless album && image_file_name.present?

    exists = album.album_photos
                  .where.not(id: id)
                  .find_by(image_file_name: image_file_name)

    return unless exists

    errors.add(:image_file_name,
               I18n.t('file_already_exists', value: image_file_name))

    throw :abort
  end

  def refresh_photos_count
    album&.refresh_photos_count!
  end

  def enqueue_album_zip_cache_cleanup
    return if destroyed_by_association.present?
    return if album_id.blank?

    target_site_id = album&.site_id
    return if target_site_id.blank?

    CleanupAlbumZipCacheJob.set(wait: Weby::AlbumZipService::PRESIGNED_URL_TTL).perform_later(target_site_id, album_id)
  rescue StandardError => e
    Rails.logger.warn("[AlbumPhoto] Failed to enqueue zip cache cleanup for album_id=#{album_id}: #{e.class} - #{e.message}")
  end

  def validate_direct_upload_metadata
    errors.add(:image, I18n.t('activerecord.errors.messages.attachment_presence')) if image_file_name.blank?

    limit = get_current_file_size_limit
    size = image_file_size.to_i
    if size <= 0 || size > limit
      limit_mb = (limit.to_f / (1024 * 1024)).round(1)
      errors.add(:image, "tamanho inválido ou acima do limite (#{limit_mb} MB)")
    end

    unless image_content_type.to_s.match?(/\Aimage\/(png|jpe?g|gif|webp|bmp)\z/i)
      errors.add(:image, "tipo de imagem não permitido (#{image_content_type.presence || 'desconhecido'})")
    end
  end

  def enqueue_media_variants_job
    return if direct_upload?
    return if destroyed_by_association.present?
    return unless saved_change_to_image_updated_at? || saved_change_to_image_fingerprint?
    return unless Weby::MediaVariantProcessor.vips_available?

    ProcessMediaVariantsJob.perform_later('AlbumPhoto', id, generate_webp: true)
  rescue StandardError => e
    Rails.logger.warn("[AlbumPhoto] Failed to enqueue media variants job for id=#{id}: #{e.class} - #{e.message}")
  end
end
