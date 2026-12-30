# frozen_string_literal: true

module API
  module V1
    class BannersController < BaseController
      before_action :authenticate_app, only: [:create, :update]

      def index
        site = get_site
        return unless site

        banner_ids = site.banner_sites.published.available.select(:sticker_banner_id)
        @banners = Sticker::Banner.where(id: banner_ids).published.available.order(id: :desc)
        render json: @banners
      end

      def show
        site = get_site
        return unless site

        shared_ids = site.banner_sites.published.available.select(:sticker_banner_id)
        @banner = Sticker::Banner.published
          .where(id: params[:id])
          .where('sticker_banners.site_id = ? OR sticker_banners.id IN (?)', site.id, shared_ids)
          .first
        return not_found :banner, params[:id] unless @banner

        render json: @banner, root: 'banner'
      end

      def create
        site = get_site
        return unless site

        @banner = Sticker::Banner.new(banner_params)
        @banner.site_id = site.id

        if create_banner(@banner, site)
          render json: @banner, root: 'data'
        else
          render json: { error: t('api.banner_not_created', default: 'Não foi possível criar o banner'), message: @banner.errors.full_messages }, status: 403
        end
      end

      def update
        site = get_site
        return unless site

        @banner = Sticker::Banner.where(id: params[:id], site_id: site.id).first
        return not_found :banner, params[:id] unless @banner

        if @banner.update(banner_params)
          render json: @banner, root: 'data'
        else
          render json: { error: t('api.banner_not_updated', default: 'Não foi possível atualizar o banner'), message: @banner.errors.full_messages }, status: 403
        end
      end

      private

      def create_banner(banner, site)
        ActiveRecord::Base.transaction do
          user_id = params[:user].presence || params.dig(:banner, :user)
          if user_id.blank?
            banner.errors.add(:base, 'Nenhum usuario informado')
            raise ActiveRecord::Rollback
          end

          user = User.find_by(id: user_id)
          if user.blank?
            banner.errors.add(:base, 'Usuario não encontrado')
            raise ActiveRecord::Rollback
          end

          banner.user = user
          if banner.banner_sites.empty?
            banner.banner_sites.build(
              site_id: site.id,
              category_list: params.dig(:banner, :category_list)
            )
          end
          banner.save!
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

      def banner_params
        params.require(:banner).permit(
          :site_id, :title, :text, :url, :target_id, :target_type,
          :repository_id, :size, :width, :height, :publish, :shareable,
          :new_tab, :date_begin_at, :date_end_at,
          { banner_sites_attributes: [:id, :site_id, :position, :category_list, :_destroy] }
        )
      end
    end
  end
end
