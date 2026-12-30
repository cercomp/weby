module API
  module V1
    class MenusController < BaseController
      def index
        site_id = params[:site_id].presence
        if site_id.blank?
          return render json: { error: 'Parâmetro site_id é obrigatório' }, status: :bad_request
        end

        params[:page] ||= 1
        site = Site.find_by(id: site_id)
        return not_found :site, site_id unless site

        @menus = site.menus
        render json: @menus
      end
    end
  end
end
