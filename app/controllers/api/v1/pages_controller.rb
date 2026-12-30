module API
  module V1
    class PagesController < BaseController
      before_action :authenticate_app, only: [:create, :update]

      def index
        site = get_site
        return unless site

        @pages = site.pages.where(publish: true)
        render json: @pages
      end

      def show
        scope = Page.where(id: params[:id], publish: true)
        scope = scope.where(site_id: params[:site_id]) if params[:site_id].present?
        @page = scope.first
        return not_found :page, params[:id] unless @page

        render json: @page.to_json(include: :i18ns), root: 'page'
      end

      def create
        @page = Page.new(page_params)
        @page.site_id ||= params[:site_id] if params[:site_id].present?

        if create_page(@page)
          render json: @page, root: 'data'
        else
          render json: {error: t('api.page_not_created'), message: @page.errors.full_messages}, status: 403
        end
      end

      def create_page page
        ActiveRecord::Base.transaction do
          # Validations
          user_id = params[:user].presence || params.dig(:page, :user)
          page.errors.add(:base, 'Nenhum usuario informado') && raise(ActiveRecord::Rollback) if user_id.blank?
          user = User.find_by(id: user_id)
          @page.user = user

          page.save!
        end
      rescue ActiveRecord::RecordInvalid
        false
      end

      # PUT /pages/1
      # PUT /pages/1.json
      def update
        scope = Page.where(id: params[:id])
        scope = scope.where(site_id: params[:site_id]) if params[:site_id].present?
        @page = scope.first
        return not_found :page, params[:id] unless @page

        if @page.update(page_params)
          render json: @page, root: 'data'
        else
          render json: {error: t('api.page_not_created'), message: @page.errors.full_messages}, status: 403
        end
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

      private

      def page_params
        params.require(:page).permit(:site_id, :publish, :slug, :text_type,
                                     { i18ns_attributes: [:id, :locale_id, :title, :text, :_destroy],
                                     related_file_ids: [] })
      end
      
    end
  end
end
