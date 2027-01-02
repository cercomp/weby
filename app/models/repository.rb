class Repository < ApplicationRecord
  include Trashable

  attr_accessor :x, :y, :w, :h, :direct_upload_key

  def direct_upload?
    direct_upload_key.present?
  end

  belongs_to :site
  belongs_to :user, optional: true # opcional para comportar os arquivos existentes

  has_many :sites, foreign_key: 'top_banner_id', dependent: :nullify
  has_many :posts_repositories, dependent: :destroy
  has_many :posts, through: :posts_repositories
  # Extensions relations
  has_many :news, class_name: 'Journal::News', dependent: :nullify
  has_many :banners, class_name: 'Sticker::Banner', dependent: :nullify
  has_many :events, class_name: 'Calendar::Event', dependent: :nullify

  has_attached_file :archive,
    styles: {
      o: "original",
      t: "320x320#",
      m: "800x600",
      g: "1600x1200"
    },
    original_style: :o,
    path: proc {
      Rails.env.production? ?
        '/up/:site_id/:style/:basename.:extension'
        : ':rails_root/public:url'
    },
    url: Rails.env.production? ? ':s3_alias_url' : '/up/:site_id/:style/:basename.:extension',
    convert_options: {
      t: "-quality 80 -strip",
      m: "-quality 80 -strip",
      g: "-quality 80 -strip"
    }
    #,processors: [:cropper]


  validates :description, presence: true

  def screen_name
    title.presence || description.presence || archive_file_name.presence || super
  end

  def uploader_user
    user || ActivityRecord.where(loggeable_type: 'Repository', loggeable_id: id, note: 'uploaded_file').order(created_at: :asc).first&.user
  end

  ALLOWED_ARCHIVE_CONTENT_TYPES = [
    %r{\Aimage/(png|jpe?g|gif|webp|bmp|tiff|x-icon|vnd\.microsoft\.icon|svg\+xml)\z}i,
    'application/pdf',
    'application/msword',
    'application/vnd.ms-excel',
    'application/vnd.ms-powerpoint',
    %r{\Aapplication/vnd\.openxmlformats-officedocument\..+\z}i,
    %r{\Aapplication/vnd\.oasis\.opendocument\..+\z}i,
    'application/rtf',
    'text/rtf',
    'text/plain',
    'text/csv',
    'text/markdown',
    'text/xml',
    'application/xml',
    'application/json',
    'application/zip',
    'application/x-zip-compressed',
    'application/x-rar-compressed',
    'application/vnd.rar',
    'application/x-7z-compressed',
    'application/gzip',
    'application/x-gzip',
    %r{\Aaudio/(mpeg|mp3|ogg|wav|x-wav|mp4|aac|webm|flac)\z}i,
    %r{\Avideo/(mp4|webm|ogg|quicktime)\z}i
  ].freeze

  BLOCKED_ARCHIVE_EXTENSIONS = %w[
    html htm xhtml js mjs cjs php phtml php5 sh bash zsh bat cmd exe msi dll com scr pif jar
  ].freeze

  validates_attachment_presence :archive,
                                message: I18n.t('activerecord.errors.messages.attachment_presence'),
                                on: :create,
                                unless: :direct_upload?

  validates_attachment_size :archive, less_than: proc { |item| item.max_file_size_bytes }, unless: :direct_upload?
  validates_attachment_content_type :archive, content_type: ALLOWED_ARCHIVE_CONTENT_TYPES, unless: :direct_upload?
  validate :validate_direct_upload_metadata, if: :direct_upload?
  validate :reject_dangerous_archive_extension
  validate :validate_archive_magic_bytes

  before_create :mark_variant_schema_v2
  after_commit :enqueue_media_variants_job, on: %i[create update]

  BLOCKED_DETECTED_CONTENT_TYPES = %w[
    text/html
    application/xhtml+xml
    application/javascript
    text/javascript
    application/x-sh
    application/x-shellscript
    application/x-php
    application/x-msdownload
    application/x-dosexec
    application/x-executable
    application/x-mach-binary
    application/x-elf
  ].freeze

  def max_file_size_bytes
    Weby::StorageClient.max_file_size_bytes
  end

  def reject_dangerous_archive_extension
    return if archive_file_name.blank?

    ext = File.extname(archive_file_name.to_s).delete_prefix('.').downcase
    if BLOCKED_ARCHIVE_EXTENSIONS.include?(ext)
      errors.add(:archive, "extensão de arquivo não permitida (.#{ext})")
    end
  end
  private :reject_dangerous_archive_extension

  def validate_archive_magic_bytes
    queued = archive.queued_for_write[:original]
    return if queued.blank? || !defined?(Marcel::MimeType)

    io = queued.respond_to?(:path) && queued.path.present? && File.exist?(queued.path) ? File.open(queued.path, 'rb') : nil
    return if io.nil?

    begin
      detected = Marcel::MimeType.for(io, name: archive_file_name)
      if BLOCKED_DETECTED_CONTENT_TYPES.include?(detected)
        errors.add(:archive, "conteúdo de arquivo não permitido (#{detected})")
      end
    ensure
      io.close unless io.closed?
    end
  rescue StandardError => e
    Rails.logger.warn("[Repository] Magic bytes check failed for archive=#{archive_file_name}: #{e.class} - #{e.message}") if defined?(Rails)
  end
  private :validate_archive_magic_bytes

  def validate_direct_upload_metadata
    errors.add(:archive, I18n.t('activerecord.errors.messages.attachment_presence')) if archive_file_name.blank?

    size = archive_file_size.to_i
    if size <= 0 || size > max_file_size_bytes
      limit_mb = (max_file_size_bytes.to_f / (1024 * 1024)).round(1)
      errors.add(:archive, "tamanho inválido ou acima do limite (#{limit_mb} MB)")
    end

    ct = archive_content_type.to_s.strip
    allowed = ALLOWED_ARCHIVE_CONTENT_TYPES.any? { |m| m.is_a?(Regexp) ? m.match?(ct) : m == ct.downcase }
    errors.add(:archive, "tipo de arquivo não permitido (#{ct.presence || 'desconhecido'})") unless allowed
  end
  private :validate_direct_upload_metadata

  def enqueue_media_variants_job
    return if direct_upload?
    return unless image?
    return unless saved_change_to_archive_updated_at? || saved_change_to_archive_fingerprint?
    return unless Weby::MediaVariantProcessor.vips_available?

    ProcessMediaVariantsJob.perform_later('Repository', id, generate_webp: true)
  rescue StandardError => e
    Rails.logger.warn("[Repository] Failed to enqueue media variants job for id=#{id}: #{e.class} - #{e.message}") if defined?(Rails)
  end
  private :enqueue_media_variants_job

  scope :description_or_filename, ->(text) {
    text = text.try(:downcase)

    where(["LOWER(repositories.description) LIKE :text OR
            LOWER(repositories.archive_file_name) LIKE :text", { text: "%#{text}%" }])
  }

  scope :content_file, ->(contents) {
    if contents.is_a?(Array)
      contents = contents.map { |content| "%#{content.gsub('+', '\\\\+')}%" }
      where('archive_content_type SIMILAR TO :values',
            values: "%(#{contents.join('|')})%")
    else
      archive_content_file(contents)
    end
  }

  scope :archive_content_file, ->(content_file) {
    where(['LOWER(archive_content_type) LIKE :content_file',
           { content_file: "%#{content_file.try(:downcase)}%" }])
  }

  before_post_process :image?, :normalize_file_name

  def will_crop?
    !x.blank? && !y.blank? && w.to_i > 0 && h.to_i > 0
  end

  def mark_variant_schema_v2
    return unless respond_to?(:archive_data) && respond_to?(:archive_data=)

    current = archive_data.is_a?(Hash) ? archive_data.dup : {}
    current['variant_schema'] ||= Weby::ShrineBridge::VARIANT_SCHEMA_V2
    self.archive_data = current
  end
  private :mark_variant_schema_v2

  def variant_schema_v2?
    respond_to?(:archive_data) && archive_data.is_a?(Hash) &&
      archive_data['variant_schema'] == Weby::ShrineBridge::VARIANT_SCHEMA_V2
  end

  def effective_style(format = :o)
    Weby::ShrineBridge.resolve_style(respond_to?(:archive_data) ? archive_data : nil, format).to_sym
  end

# Metodo para incluir a url do arquivo no json (dual-read Shrine -> Paperclip)
  def archive_url(format = :o)
    resolved = effective_style(format)
    if respond_to?(:archive_data) && archive_data.is_a?(Hash) && archive_data['id'].present?
      return Weby::ShrineBridge.url_for(archive_data, style: resolved, scope: :default)
    end
    archive.url(resolved)
  end

  def webp_available_for?(style)
    resolved = effective_style(style)
    return false if resolved == :o
    return false unless respond_to?(:archive_data) && archive_data.is_a?(Hash)

    Array(archive_data['webp_styles']).include?(resolved.to_s)
  end

  def image?
    archive_content_type.include?('image') && !archive_content_type.include?('svg')
  end

  def svg?
    archive_content_type.include?('image') && archive_content_type.include?('svg')
  end

  def flash?
    archive_content_type.include?('flash') || archive_content_type.include?('shockwave')
  end

  def audio?
    archive_content_type.include?('audio')
  end

  # Removing characters in conflict with paperclip
  # TODO: Review thie method
  def normalize_file_name
    archive.instance_write(:file_name, CGI.unescape(archive.original_filename))
  end

  validate :unique_archive_file_name

  def unique_archive_file_name
    check_repo = Repository.unscoped.where(site_id: site_id, archive_file_name: archive_file_name)
    if persisted?
      check_repo = check_repo.where.not(id: id)
    end

    if check_repo.exists?
      check_repo = check_repo.first
      errors.add(:archive_file_name, I18n.t(check_repo.is_trashed? ? 'file_already_exists_trash' : 'file_already_exists', value: check_repo.archive_file_name))
    end
  end
  private :unique_archive_file_name

  # Reprocessamento de imagens para (re)gerar os thumbnails quando necessário
  def reprocess
    archive.reprocess! #if need_reprocess?
  # rescue Errno::ENOENT => e
  #   File.open(Rails.root.join('log/error.log'), 'a') do |f|
  #     f.write("=> Erro no reprocess: #{e}\n")
  #   end
  end

  def increment_filename
    idx = 1
    if ( m = self.archive_file_name.match(/\-(\d{1,4})\.\w{3,4}$/) )
      idx = m[1].to_i + 1
    else
      self.archive_file_name.gsub!(/\.(\w{3,4})$/, "-#{idx}.\\1")
    end

    loop do
      self.archive_file_name.gsub!(/\-(\d{1,4})\.(\w{3,4})$/, "-#{idx}.\\2")
      idx += 1
      break if !Repository.where(site_id: site_id).exists?(archive_file_name: self.archive_file_name)
    end
  end

  def as_json(options = {})
    json = super(options)
    json[:archive_url] = archive_url(:o)
    json[:file_url] = self.archive.path(:o)
    json[:original_path] = archive_url(:o)
    json[:large_path] = archive_url(:g)
    json[:little_path] = archive_url(:l)
    json[:medium_path] = archive_url(:m)
    json[:mini_path] = archive_url(:i)
    json[:thumb_path] = archive_url(:t)
    json
  end

  def self.import(attrs, options = {})
    return attrs.each { |attr| import attr, options } if attrs.is_a? Array

    import_context = options[:import_context] || Weby::ImportContext.new
    attrs = attrs.dup
    attrs = attrs['repository'] if attrs.key? 'repository'
    id = attrs['id']
    attrs.except!('id', 'created_at', 'updated_at', 'deleted_at', 'site_id', 'type', '@type')

    attrs['user_id'] = options[:user] unless User.unscoped.find_by(id: attrs['user_id'])

    repo = self.find_by(archive_file_name: attrs['archive_file_name'], site_id: options[:site_id]) || self.create!(attrs)
    if repo.persisted?
      import_context.register_repository(id, repo.id)
    end
  end

  private

  def need_reprocess?
    image? && !has_all_formats?
  end

  def has_all_formats? # only works for local storage
    archive.options[:styles].each_key do |format|
      return false unless exists_archive?(format)
    end
    true
  end

  def exists_archive?(format = nil)
    FileTest.exist?(archive.path(format))
  end
end
