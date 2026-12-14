module Journal
  class NewsController < Journal::ApplicationController
    FEED_DEFAULT_PER_PAGE = 10
    FEED_MAX_PER_PAGE = 20
    DEFAULT_FEED_CACHE_TTL_SECONDS = 900
    FEED_RACE_CONDITION_TTL_SECONDS = 30

    layout :choose_layout

    skip_before_action :verify_authenticity_token, only: :show

    helper_method :sort_column
    before_action :check_current_site
    before_action :load_extension, only: [:index, :show]
    before_action :find_news, only: :show

    respond_to :html, :js, :json, :rss, :atom

    def index
      return render_cached_feed if feed_request?

      if !request.format.html?
        desc_default_direction
        @news_sites = Journal::News.get_news(current_site, params.merge(sort_column: sort_column, sort_direction: sort_direction))
      end

      respond_with(@news_sites) do |format|
        format.json { render json: @news_sites.map{|ns| ns.news }.compact, root: 'news', meta: { total: @news_sites.total_count } }
      end
    end

    def show
      return unless @news

      # Permite visualização se:
      # 1. A notícia está publicada, OU
      # 2. O usuário é o autor da notícia, OU
      # 3. O usuário tem permissão de visualizar notícias
      unless @news.published? || @news.user == current_user || check_permission(Journal::Admin::NewsController, [:show])
        redirect_to main_app.root_path, alert: t("access_denied_page")
        return
      end

      if request.path != news_path(@news)
        redirect_to news_path(@news), status: :moved_permanently
        return
      end
    end

    private

    def feed_request?
      request.format.rss? || request.format.atom?
    end

    def render_cached_feed
      request.session_options[:skip] = true
      ttl = feed_cache_ttl
      expires_in ttl, public: true

      xml_body = Rails.cache.fetch(
        feed_cache_key,
        expires_in: ttl,
        race_condition_ttl: FEED_RACE_CONDITION_TTL_SECONDS.seconds
      ) do
        desc_default_direction
        feed_params = params.merge(
          per_page: effective_feed_per_page,
          sort_column: sort_column,
          sort_direction: sort_direction
        )
        @news_sites = Journal::News.get_news(current_site, feed_params)
        render_to_string(action: :index, layout: false, formats: [request.format.symbol])
      end

      render xml: xml_body, content_type: Mime[:xml]
    end

    def effective_feed_per_page
      raw = params[:per_page].to_i
      return FEED_DEFAULT_PER_PAGE unless raw.positive?

      [raw, FEED_MAX_PER_PAGE].min
    end

    def feed_cache_ttl
      raw = ENV['FEED_CACHE_TTL_SECONDS'].to_i
      (raw.positive? ? raw : DEFAULT_FEED_CACHE_TTL_SECONDS).seconds
    end

    def feed_cache_key
      page = params[:page].to_i
      page = 1 if page <= 0
      [
        'weby:feed:v1',
        current_site.id,
        I18n.locale,
        request.format.symbol,
        page,
        effective_feed_per_page,
        params[:tags].to_s,
        params[:search].to_s,
        params[:sort].to_s,
        params[:direction].to_s
      ].join(':')
    end

    def sort_column
      params[:sort].present? ? params[:sort] : 'journal_news.created_at'
    end

    def check_current_site
      render_404 unless current_site
    end
  end
end
