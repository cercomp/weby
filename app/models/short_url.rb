require 'securerandom'
require 'uri'

class ShortUrl < ApplicationRecord
  CODE_ALPHABET = 'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789'.chars.freeze
  DEFAULT_CODE_LENGTH = 6
  MAX_GENERATION_ATTEMPTS = 12
  CODE_FORMAT = /\A[a-zA-Z0-9_-]{2,64}\z/

  RESERVED_CODES = %w[
    admin api assets health up search events calendar news pages albums
    sitemap feed r p n e a login logout users sites extensions
  ].freeze

  ALLOWED_SORT_COLUMNS = %w[
    short_urls.id
    short_urls.code
    short_urls.title
    short_urls.clicks_count
    short_urls.active
    short_urls.created_at
    short_urls.expires_at
  ].freeze

  belongs_to :site
  belongs_to :user, optional: true

  before_validation :normalize_fields
  before_validation :assign_generated_code, on: :create

  validates :site, presence: true
  validates :code,
            presence: true,
            format: { with: CODE_FORMAT },
            uniqueness: { scope: :site_id, case_sensitive: false }
  validates :target_url, presence: true, length: { maximum: 2048 }
  validates :title, length: { maximum: 255 }, allow_blank: true

  validate :code_not_reserved
  validate :validate_target_url_safety

  scope :active_only, -> { where(active: true) }
  scope :available, -> { active_only.where('expires_at IS NULL OR expires_at > ?', Time.current) }
  scope :with_search, ->(term) {
    if term.present?
      pattern = "%#{term.to_s.strip.downcase}%"
      where(
        'LOWER(short_urls.code) LIKE :q OR LOWER(short_urls.target_url) LIKE :q OR LOWER(COALESCE(short_urls.title, \'\')) LIKE :q',
        q: pattern
      )
    else
      all
    end
  }

  def self.generate_unique_code(site_id, length = DEFAULT_CODE_LENGTH)
    MAX_GENERATION_ATTEMPTS.times do
      candidate = Array.new(length) { CODE_ALPHABET[SecureRandom.random_number(CODE_ALPHABET.length)] }.join
      next if RESERVED_CODES.include?(candidate.downcase)
      return candidate unless where(site_id: site_id).where('LOWER(code) = ?', candidate.downcase).exists?
    end
    Array.new(length + 2) { CODE_ALPHABET[SecureRandom.random_number(CODE_ALPHABET.length)] }.join
  end

  def self.find_active_by_code(site, raw_code)
    return nil if site.nil? || raw_code.blank?

    record = where(site_id: site.id).where('LOWER(code) = ?', raw_code.to_s.strip.downcase).first
    record&.available? ? record : nil
  end

  def self.find_or_create_for_site!(site:, target_url:, title: nil, user: nil, request_host: nil)
    normalized_target = normalize_target_url_value(target_url, request_host: request_host)
    existing = where(site_id: site.id, target_url: normalized_target).available.order(id: :asc).first
    return existing if existing

    record = new(
      site: site,
      user: user,
      target_url: normalized_target,
      title: title.to_s.strip.presence,
      active: true
    )
    record.request_host = request_host
    record.save!
    record
  end

  def self.normalize_target_url_value(raw_url, request_host: nil)
    url = raw_url.to_s.strip
    return url if url.empty? || url.start_with?('/')

    uri = URI.parse(url)
    if request_host.present? && uri.host.present? && uri.host.casecmp?(request_host.to_s)
      path = uri.path.to_s.empty? ? '/' : uri.path
      path = "#{path}?#{uri.query}" if uri.query.present?
      path = "#{path}##{uri.fragment}" if uri.fragment.present?
      return path
    end
    url
  rescue URI::InvalidURIError
    url
  end

  attr_accessor :request_host

  def available?
    active? && (expires_at.nil? || expires_at > Time.current)
  end

  def expired?
    expires_at.present? && expires_at <= Time.current
  end

  def external_target?
    target_url.to_s.match?(/\Ahttps?:\/\//i)
  end

  def register_click!
    self.class.where(id: id).update_all('clicks_count = clicks_count + 1')
  end

  def short_path
    "/r/#{code}"
  end

  def full_short_url(base_url)
    return short_path if base_url.blank?

    "#{base_url.to_s.chomp('/')}#{short_path}"
  end

  private

  def normalize_fields
    self.code = code.to_s.strip if code.present?
    self.title = title.to_s.strip.presence
    self.target_url = target_url.to_s.strip if target_url.present?
  end

  def assign_generated_code
    return if code.present? || site_id.blank?

    self.code = self.class.generate_unique_code(site_id)
  end

  def code_not_reserved
    return if code.blank?

    if RESERVED_CODES.include?(code.downcase)
      errors.add(:code, :reserved)
    end
  end

  def validate_target_url_safety
    return if target_url.blank?

    if target_url.match?(/[\r\n\0]/)
      errors.add(:target_url, :invalid)
      return
    end

    # Reject protocol-relative URLs like //evil.com
    if target_url.start_with?('//')
      errors.add(:target_url, :invalid)
      return
    end

    if target_url.start_with?('/')
      if code.present? && target_url.downcase.start_with?("/r/#{code.downcase}")
        errors.add(:target_url, :redirect_loop)
      end
      return
    end

    begin
      uri = URI.parse(target_url)
    rescue URI::InvalidURIError
      errors.add(:target_url, :invalid)
      return
    end

    unless %w[http https].include?(uri.scheme&.downcase) && uri.host.present?
      errors.add(:target_url, :invalid_scheme)
      return
    end

    if code.present? && uri.path.to_s.downcase == "/r/#{code.downcase}"
      errors.add(:target_url, :redirect_loop)
      return
    end

    unless external_host_allowed?(uri.host)
      errors.add(:target_url, :external_not_allowed)
    end
  end

  def external_host_allowed?(target_host)
    return true if same_domain_host?(target_host)
    return false unless site

    ext = site.extensions.detect { |e| e.name.to_s == 'shortener' }
    return false unless ext

    ext.respond_to?(:allow_external_urls) && ActiveModel::Type::Boolean.new.cast(ext.allow_external_urls)
  end

  def same_domain_host?(target_host)
    host = target_host.to_s.downcase
    return true if request_host.present? && host == request_host.to_s.downcase

    if site&.domain.present?
      site_domain = site.domain.to_s.downcase.sub(%r{\Ahttps?://}, '').split('/').first.to_s.split(':').first
      return true if site_domain.present? && (host == site_domain || host.end_with?(".#{site_domain}"))
    end

    if defined?(Weby::Settings::Weby) && Weby::Settings::Weby.respond_to?(:domain)
      weby_domain = Weby::Settings::Weby.domain.to_s.downcase.split(':').first
      return true if weby_domain.present? && (host == weby_domain || host.end_with?(".#{weby_domain}"))
    end

    false
  end
end
