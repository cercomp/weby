class Sites::ShortUrlsController < ApplicationController
  before_action :check_current_site

  def redirect
    unless current_site.has_extension('shortener')
      render_404
      return
    end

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

  private

  def check_current_site
    render_404 unless current_site
  end

  def bot_request?
    defined?(Weby::Bots) && Weby::Bots.is_a_bot?(request.user_agent)
  end
end
