# coding: utf-8
require 'securerandom'
require 'socket'

class ErrorLog < ApplicationRecord
  belongs_to :site, optional: true
  belongs_to :user, optional: true

  validates :error_code, presence: true, uniqueness: true
  validates :exception_class, presence: true

  MAX_MESSAGE_LENGTH = 10_000
  MAX_BACKTRACE_LENGTH = 30_000
  MAX_PARAMS_LENGTH = 10_000
  MAX_URL_LENGTH = 2_000
  MAX_USER_AGENT_LENGTH = 1_000

  scope :search, ->(text) {
    if text.present?
      term = "%#{text.to_s.strip.downcase}%"
      where(
        'LOWER(error_logs.error_code) LIKE :term OR
         LOWER(COALESCE(error_logs.request_id, \'\')) LIKE :term OR
         LOWER(error_logs.exception_class) LIKE :term OR
         LOWER(COALESCE(error_logs.message, \'\')) LIKE :term OR
         LOWER(COALESCE(error_logs.url, \'\')) LIKE :term OR
         LOWER(COALESCE(error_logs.params, \'\')) LIKE :term',
        term: term
      )
    end
  }

  scope :by_site_id, ->(sid) { where(site_id: sid) if sid.present? }
  scope :by_exception_class, ->(klass) { where(exception_class: klass) if klass.present? }

  scope :by_date_range, ->(start_d, end_d) {
    rel = all
    if start_d.present?
      begin
        d = start_d.include?('/') ? Date.strptime(start_d, '%d/%m/%Y') : Date.parse(start_d)
        rel = rel.where('error_logs.created_at >= ?', d.beginning_of_day)
      rescue ArgumentError, Date::Error
      end
    end
    if end_d.present?
      begin
        d = end_d.include?('/') ? Date.strptime(end_d, '%d/%m/%Y') : Date.parse(end_d)
        rel = rel.where('error_logs.created_at <= ?', d.end_of_day)
      rescue ArgumentError, Date::Error
      end
    end
    rel
  }

  def self.generate_error_code(request_id = nil, time: Time.current)
    date_prefix = time.strftime('%y%m%d')
    cleaned = request_id.to_s.gsub(/[^a-zA-Z0-9]/, '')
    token = cleaned.length >= 8 ? cleaned[0, 8].upcase : SecureRandom.hex(4).upcase
    "#{date_prefix}-#{token}"
  end

  def self.record_exception(error_code:, exception:, request:, site: nil, user: nil, backtrace: nil, hostname: nil)
    backtrace_text = Array(backtrace).join("\n")
    filtered_params = begin
      request.filtered_parameters.inspect
    rescue StandardError
      '[unavailable]'
    end

    create(
      error_code: error_code.to_s,
      request_id: request.try(:request_id),
      site_id: site.try(:id),
      user_id: user.try(:id),
      exception_class: exception.class.to_s,
      message: truncate_text(exception.message.to_s, MAX_MESSAGE_LENGTH),
      backtrace: truncate_text(backtrace_text, MAX_BACKTRACE_LENGTH),
      http_method: request.try(:request_method),
      url: truncate_text("#{request.try(:host_with_port)}#{request.try(:fullpath)}", MAX_URL_LENGTH),
      params: truncate_text(filtered_params, MAX_PARAMS_LENGTH),
      ip_address: request.try(:remote_ip),
      user_agent: truncate_text(request.try(:user_agent).to_s, MAX_USER_AGENT_LENGTH),
      hostname: hostname.presence || safe_hostname,
      created_at: Time.current
    )
  rescue StandardError => e
    Rails.logger.error("[WEBY_500] Failed to persist ErrorLog #{error_code}: #{e.class}: #{e.message}") if defined?(Rails) && Rails.logger
    nil
  end

  def self.prune_older_than!(days = 90)
    retention_days = [days.to_i, 1].max
    where('created_at < ?', retention_days.days.ago).delete_all
  end

  def self.truncate_text(text, max_length)
    str = text.to_s
    return str if str.length <= max_length

    "#{str[0, max_length]}... [truncated]"
  end

  def self.safe_hostname
    Socket.gethostname
  rescue StandardError
    'unknown'
  end
end
