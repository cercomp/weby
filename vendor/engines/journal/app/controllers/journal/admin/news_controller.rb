module Journal::Admin
  class NewsController < Journal::ApplicationController
    include ActsToToggle

    before_action :require_user
    before_action :check_authorization
    before_action :status_types, only: [:new, :edit, :create, :update, :index]
    before_action :find_news, only: [:show, :edit, :update]

    respond_to :html, :js

    helper_method :sort_column

    def index
      @newslist = get_news
      @newsletter = current_site.active_skin.components.find_by_name("newsletter")
      respond_with(:admin, @newslist) do |format|
        if params[:template]
          format.js { render "#{params[:template]}" }
          format.html { render partial: "#{params[:template]}", layout: false }
        end
      end
    end

    RECYCLE_BIN_SORT_COLUMNS = %w[
      journal_news.deleted_at
      journal_news.created_at
      journal_news.id
      users.first_name
      tags.name
    ].freeze

    def recycle_bin
      params[:sort] ||= 'journal_news.deleted_at'
      params[:direction] ||= 'desc'
      safe_order = Weby::SortSanitizer.sanitize(params[:sort], sort_direction, allowed: RECYCLE_BIN_SORT_COLUMNS, default_column: 'journal_news.deleted_at', default_direction: 'desc')
      @newslist = Journal::News.all.trashed.where(site_id: current_site.id).includes(:user, :news_sites).
        order(safe_order).
        page(params[:page]).per(params[:per_page])
    end

      def toggle_publish
        Rails.logger.info "PARAMS: #{params.inspect}"
        @news = Journal::News.find_by(id: params[:id]) || Journal::News.find_by(slug: params[:id])
        if @news.nil?
          render json: { error: 'News not found' }, status: 404
          return
        end
        Rails.logger.info "News found: #{@news.id}, status before: #{@news.status}"
        result = if params[:publish].present?
          @news.update(status: "published")
        else
          @news.update(status: "draft")
        end
        if !result
          render json: { error: @news.errors.full_messages }, status: 422
          return
        end
        Rails.logger.info "UPDATE RESULT: #{result}, STATUS: #{@news.status}"
        respond_to do |format|
          format.json do
            status = @news.status == "published"
            # Renderiza o novo HTML do status
            status_html = view_context.news_status(@news)
            render json: {
              ok: result,
              message: t('successfully_updated'),
              icon: ActionController::Base.helpers.asset_url("#{result ? 'true' : 'false'}.png"),
              status: status,
              title: status ? t('enable') : t('disable'),
              status_html: status_html,
              news_id: @news.id
            }
          end
          format.html { redirect_to admin_news_index_path }
        end
      end

    def get_news
  case params[:template]
  when 'tiny_mce'
    params[:per_page] = 7
  end
  params[:direction] ||= 'desc'

  news_sites = current_site.news_sites
  @news = []
  news_sites.each do |sites|
    @news << sites.journal_news_id
  end

  news = Journal::News.where('journal_news.id in (?)', @news)
    .includes(:user, :site, i18ns: :locale, news_sites: :categories)
    .where(sites: {status: 'active'})
    .with_search(params[:search], 1) # 1 = busca com AND entre termos

  if params[:template] == 'list_popup'
    news = news.published
  end
  if sort_column == 'journal_news_i18ns.title'
    news = news.where(locales: {name: I18n.locale})
  end
  if params[:status_filter].present?
    if params[:status_filter] == 'scheduled'
      news = news.scheduled
    elsif params[:status_filter] == 'published'
      news = news.published.available
    elsif Journal::News::STATUS_LIST.include?(params[:status_filter])
      news = news.send(params[:status_filter])
    end
  end

  # --- Filtro por data ---
  if params[:start_date].present? || params[:end_date].present?
    # Converte formato brasileiro DD/MM/YYYY para YYYY-MM-DD se necessário
    start_date_str = params[:start_date].present? ? params[:start_date] : '01/01/2000'
    end_date_str = params[:end_date].present? ? params[:end_date] : Time.current.strftime('%d/%m/%Y')

    # Converte para formato internacional se estiver em formato brasileiro
    if start_date_str =~ /\d{2}\/\d{2}\/\d{4}/
      start_date_str = start_date_str.split('/').reverse.join('-')
    end
    if end_date_str =~ /\d{2}\/\d{2}\/\d{4}/
      end_date_str = end_date_str.split('/').reverse.join('-')
    end

    begin_at = Time.zone.parse(start_date_str)
    end_at = Time.zone.parse(end_date_str)
    news = news.where("journal_news.created_at BETWEEN ? AND ?",
      begin_at.beginning_of_day,
      end_at.end_of_day)
  end
  # -----------------------

  news = news.order(sort_column + ' ' + sort_direction).page(params[:page]).per(params[:per_page])
end

    private :get_news

    def fronts
      base_fronts = current_site.news_sites
        .available_fronts
        .joins(news: :site)
        .where(sites: { status: 'active' }, journal_news: { deleted_at: nil })

      @front_categories = base_fronts.uniq_category_counts.map(&:name) unless request.xhr?

      selected_categories = Array(params[:categories]).map { |c| c.to_s.strip }.reject(&:blank?)

      fronts_scope = base_fronts.includes(:categories, news: [:user, :site, { i18ns: :locale }])
      fronts_scope = fronts_scope.tagged_with(selected_categories, on: :categories, any: true) if selected_categories.any?
      fronts_scope = fronts_scope.with_search(params[:search], 1) if params[:search].present?

      @newslist = fronts_scope
        .order(position: :desc, id: :desc)
        .page(params[:page])
        .per(params[:per_page].presence || per_page_default)
    end

    def show
      @news = @news.in(params[:show_locale])
      respond_with(:admin, @news)
    end

    def new
      @news = current_site.news.new_or_clone(params[:copy_from])
      @draft = get_draft('')
    end

    def edit
      @draft = get_draft(@news.id)
    end

    def share
      # Verificar se a noticia ja nao foi compartilhada
      news_site = Journal::NewsSite.find_by(journal_news_id: params[:id], site_id: params[:site_id])
      if news_site.blank?
        news_site = Journal::NewsSite.create!(site_id: params[:site_id], journal_news_id: params[:id], front: true)
        record_activity('shared_news', news_site.news)
      end
      tags = unescape_param(params[:tag]).to_s.split(',').map(&:strip)
      if tags.present?
        news_site.category_list.add(*tags)
        news_site.save!
      end
      flash[:notice] = t('.news_shared')
      redirect_back(fallback_location: root_url(subdomain: current_site))
    end

    def unshare
      @news = Journal::NewsSite.where(site_id: current_site.id, journal_news_id: params[:id])
      log_news = @news.first
      @news.destroy_all
      record_activity('unshared_news', log_news) if log_news
      flash[:success] = t('.unshared_news')
      redirect_to admin_news_index_path
    end

    def create
      @news = Journal::News.new(news_params)
      @news.site = current_site
      @news.user = current_user
      if @news.save
        set_draft(nil, '')
      end
      record_activity('created_news', @news)
      respond_with(:admin, @news)
    end

    def update
      params[:news][:related_file_ids] ||= []
      if @news.update(news_params)
        set_draft(nil, @news.id)
        record_activity('updated_news', @news)
      end
      respond_with(:admin, @news)
    end

    def update_draft
      if set_draft(params[:news], params[:news_id])
        render json: {ok: true, message: t('.draft_saved')}
      else
        render json: {ok: false}
      end
    end

    def restore_draft
      render json: get_draft(params[:news_id])
    end

    def cancel
      set_draft(nil, params[:news_id])
      redirect_to admin_news_index_path
    end

    def status_types
      @status_types = Journal::News::STATUS_LIST.map { |el| [t("journal.admin.news.form.#{el}"), el] }
      @status_types << [t("journal.admin.news.status.scheduled", default: "Agendada"), 'scheduled'] if action_name == 'index'
    end
    private :status_types

    def destroy
      @news = current_site.news.unscoped.find(params[:id])
      if @news.trash
        if @news.persisted?
          record_activity('moved_news_to_recycle_bin', @news)
          flash[:success] = t('moved_news_to_recycle_bin')
        else
          record_activity('destroyed_news', @news)
          flash[:success] = t('successfully_deleted')
        end
      else
        flash[:error] = @news.errors.full_messages.join(', ')
      end

      redirect_to @news.persisted? ? admin_news_index_path : recycle_bin_admin_news_index_path
    end

    def destroy_many
      current_site.news_sites.includes(:news).where(id: params[:ids].split(',')).each do |ns|
        if ns.news.site_id == current_site.id
          if ns.news.trash
            record_activity('moved_news_to_recycle_bin', ns.news)
            flash[:success] = t('moved_news_to_recycle_bin')
          end
        else
          if ns.destroy
            record_activity('unshared_news', ns.news)
            flash[:success] = t('moved_news_to_recycle_bin')
          end
        end
      end
      redirect_back(fallback_location: admin_news_index_path)
    end

    def recover
      @news = current_site.news.trashed.find(params[:id])
      if @news.untrash
        flash[:success] = t('successfully_restored')
      end
      record_activity('restored_news', @news)
      redirect_back(fallback_location: recycle_bin_admin_news_index_path)
    end

    def empty_bin
      if current_site.news.trashed.destroy_all
        flash[:success] = t('successfully_deleted')
      end
      redirect_to recycle_bin_admin_news_index_path
    end

    def newsletter
      @news = Journal::News.unscoped.where(site_id: current_site).find(params[:id]).in(params[:show_locale])
      @newsletter = Weby::Components.factory(current_site.active_skin.components.find_by_name('newsletter'))
      @emails_id = Journal::Newsletter.by_site(current_site.id).ids.join(",")
      @emails_value = Journal::Newsletter.show_emails(current_site.id)
      @histories = Journal::NewsletterHistories.sent(current_site.id, @news.id)
      @order_by_emails = Journal::Newsletter.by_site(current_site.id).order('email')
      respond_with(:admin, @news)
    end

    def newsletter_histories
      if (params[:from].blank? || params[:to].blank? || params[:subject].blank?)
        flash[:error] = t('.field_blank')
        redirect_back(fallback_location: newsletter_admin_news_path)
      else
        history = Journal::NewsletterHistories.new
        history.site_id = current_site.id
        history.news_id = params[:id]
	      history.user_id = current_user.id
        history.emails = params[:ids]
        history.save
        news = Journal::News.where(site_id: current_site).find(params[:id]).in(params[:show_locale])
        Journal::NewsletterMailer.news_email(params[:from], params[:to], params[:subject], current_site, news).deliver_now
        flash[:success] = t('.successfully_send')
        redirect_to admin_news_index_path
      end
    end

    private

    def set_draft value, news_id
      current_user.preferences['draft'] ||= {}
      current_user.preferences['draft'][current_site.id] ||= {}
      current_user.preferences['draft'][current_site.id][news_id] = value
      current_user.save
    end

    def get_draft news_id
      current_user.preferences.dig('draft', current_site.id.to_s, news_id.to_s)
    end

    def resource_for_toggle
      Journal::NewsSite.find(params[:id])
    end

    def sort_column
      params[:sort] || 'journal_news.id'
    end

    def news_params
      params.require(:news).permit(:source, :url, :slug, :image, :status, :date_begin_at, :date_end_at, :text_type,
                                   { news_sites_attributes: [:id, :site_id, :journal_news_id,
                                                              :category_list, :front],
                                     i18ns_attributes: [:id, :locale_id, :title,
                                                        :summary, :text, :_destroy],
                                     related_file_ids: [] })
    end

  end
end
