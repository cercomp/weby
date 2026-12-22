class Sites::PagesController < ApplicationController
  include CheckSlug

  layout :choose_layout

  helper_method :sort_column
  before_action :check_current_site
  before_action :find_page, only: :show

  respond_to :html, :js, :json

  def index
    desc_default_direction
    @pages = Page.get_pages current_site, params.merge(sort_column: sort_column, sort_direction: sort_direction)
    respond_with(@pages) do |format|
      format.json { render json: @pages, root: 'pages', meta: { total: @pages.total_count } }
    end
  end

  def show
    raise ActiveRecord::RecordNotFound if @page.nil? || (!@page.publish && @page.user != current_user)
    if request.path != site_page_path(@page)
      redirect_to site_page_path(@page), status: :moved_permanently
      return
    end
  end

  def redirect
    @news = Journal::News.find(params[:id])
    redirect_to @news.url.blank? ? news_url(@news, subdomain: @news.site) : @news.url
  end

  def sitemap
    @menus = current_site.active_skin.components.where(name: 'menu', publish: true).map do |component|
      Weby::Components.factory(component).menu
    end.compact.sort_by(&:position)
  end

  def frame
    result = Weby::SafeFrameFetcher.fetch(params[:url].to_s)
    sanitized = Weby::SafeFrameFetcher.sanitize_html(result.body)

    response.set_header('Content-Security-Policy', Weby::SafeFrameFetcher::RESTRICTIVE_CSP)
    response.set_header('X-Content-Type-Options', 'nosniff')
    render html: sanitized.html_safe, layout: false
  rescue Weby::SafeFrameFetcher::InvalidUrlError,
         Weby::SafeFrameFetcher::BlockedAddressError,
         Weby::SafeFrameFetcher::TooManyRedirectsError,
         Weby::SafeFrameFetcher::UnsupportedContentTypeError
    render plain: 'URL inválida', status: :unprocessable_entity
  rescue Weby::SafeFrameFetcher::TimeoutError
    render plain: 'Tempo limite ao carregar URL', status: :gateway_timeout
  rescue Weby::SafeFrameFetcher::ResponseTooLargeError,
         Weby::SafeFrameFetcher::FetchError
    render plain: 'Erro ao carregar URL', status: :bad_gateway
  end

  private

  def sort_column
    params[:sort] || 'pages.id'
  end

  def check_current_site
    render_404 unless current_site
  end
end
