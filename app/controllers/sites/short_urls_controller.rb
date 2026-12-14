class Sites::ShortUrlsController < ApplicationController
  ALLOWED_PUBLIC_PATH_REGEX = %r{\A/(?:p|n|e|a)/[a-zA-Z0-9._~/%-]+\z|\A/(?:events|news|pages|albums)\z}

  before_action :check_current_site

  def redirect
    short_url = ShortUrl.find_active_by_code(current_site, params[:code])
    unless short_url
      render_404
      return
    end

    unless bot_request?
      short_url.register_click!
    end

    response.headers['Cache-Control'] = 'no-store'
    redirect_to short_url.target_url, status: :found, allow_other_host: short_url.external_target?
  end

  def shorten
    if bot_request?
      head :forbidden
      return
    end

    canonical_path = self.class.canonical_public_path(params[:target_url], request_host: request.host)
    unless canonical_path
      render json: { error: 'URL inválida para encurtamento automático.' }, status: :unprocessable_entity
      return
    end

    short_url = ShortUrl.find_or_create_for_site!(
      site: current_site,
      target_url: canonical_path,
      title: params[:title].to_s.strip[0, 255],
      user: respond_to?(:current_user) ? current_user : nil,
      request_host: request.host
    )

    render json: {
      code: short_url.code,
      short_path: short_url.short_path,
      short_url: short_url.full_short_url(request.base_url),
      target_url: short_url.target_url
    }, status: :ok
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.to_sentence }, status: :unprocessable_entity
  end

  def self.canonical_public_path(raw_url, request_host: nil)
    normalized = ShortUrl.normalize_target_url_value(raw_url, request_host: request_host)
    return nil if normalized.blank? || !normalized.start_with?('/')
    return nil if normalized.start_with?('//') || normalized.match?(/[\r\n\0]/)

    # Strip query strings and fragments so canonical content paths never create duplicate short URLs
    clean_path = normalized.split(/[?#]/, 2).first.to_s.sub(%r{/\z}, '')
    clean_path = '/' if clean_path.empty?
    return nil unless clean_path.match?(ALLOWED_PUBLIC_PATH_REGEX)

    clean_path
  end

  private

  def check_current_site
    render_404 unless current_site
  end

  def bot_request?
    defined?(Weby::Bots) && Weby::Bots.is_a_bot?(request.user_agent)
  end
end
