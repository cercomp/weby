# frozen_string_literal: true

module API
  module V1
    class NewsController < BaseController
      before_action :authenticate_app, only: [:create, :update]

      def index
        site = get_site
        return unless site

        news_ids = site.news_sites.available.published.select(:journal_news_id)
        @news = Journal::News.where(id: news_ids).published.order(date_begin_at: :desc, id: :desc)
        render json: @news
      end

      def show
        site = get_site
        return unless site

        shared_ids = site.news_sites.select(:journal_news_id)
        @news = Journal::News.published
          .where(id: params[:id])
          .where('journal_news.site_id = ? OR journal_news.id IN (?)', site.id, shared_ids)
          .first
        return not_found :news, params[:id] unless @news

        render json: @news.to_json(include: :i18ns), root: 'news'
      end

      def create
        site = get_site
        return unless site

        @news = Journal::News.new(news_params)
        @news.site_id = site.id

        if create_news(@news, site)
          render json: @news, root: 'data'
        else
          render json: { error: t('api.news_not_created', default: 'Não foi possível criar a notícia'), message: @news.errors.full_messages }, status: 403
        end
      end

      def update
        site = get_site
        return unless site

        @news = Journal::News.where(id: params[:id], site_id: site.id).first
        return not_found :news, params[:id] unless @news

        if @news.update(news_params)
          render json: @news, root: 'data'
        else
          render json: { error: t('api.news_not_updated', default: 'Não foi possível atualizar a notícia'), message: @news.errors.full_messages }, status: 403
        end
      end

      private

      def create_news(news, site)
        ActiveRecord::Base.transaction do
          user_id = params[:user].presence || params.dig(:news, :user)
          if user_id.blank?
            news.errors.add(:base, 'Nenhum usuario informado')
            raise ActiveRecord::Rollback
          end

          user = User.find_by(id: user_id)
          if user.blank?
            news.errors.add(:base, 'Usuario não encontrado')
            raise ActiveRecord::Rollback
          end

          news.user = user
          news.status ||= 'draft'
          if news.news_sites.empty?
            news.news_sites.build(
              site_id: site.id,
              front: params.dig(:news, :front) || false,
              category_list: params.dig(:news, :category_list)
            )
          end
          news.save!
        end
      rescue ActiveRecord::RecordInvalid
        false
      end

      def get_site
        site_id = params[:site_id].presence
        if site_id.blank?
          render json: { error: 'Parâmetro site_id é obrigatório' }, status: :bad_request
          return nil
        end

        @site = Site.find_by(id: site_id)
        unless @site
          not_found :site, site_id
          return nil
        end

        @site
      end

      def news_params
        params.require(:news).permit(
          :site_id, :status, :slug, :source, :url, :date_begin_at, :date_end_at,
          :repository_id, :text_type, :front,
          { i18ns_attributes: [:id, :locale_id, :title, :summary, :text, :_destroy],
            related_file_ids: [],
            news_sites_attributes: [:id, :site_id, :front, :position, :category_list, :_destroy] }
        )
      end
    end
  end
end
