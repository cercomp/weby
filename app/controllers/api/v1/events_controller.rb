# frozen_string_literal: true

module API
  module V1
    class EventsController < BaseController
      before_action :authenticate_app, only: [:create, :update]

      def index
        site = get_site
        return unless site

        shared_ids = site.event_sites.pluck(:calendar_event_id)
        @events = if shared_ids.present?
                    Calendar::Event.where('calendar_events.site_id = ? OR calendar_events.id IN (?)', site.id, shared_ids)
                  else
                    Calendar::Event.where(site_id: site.id)
                  end
        @events = @events.order(begin_at: :desc, id: :desc)
        render json: @events
      end

      def show
        site = get_site
        return unless site

        shared_ids = site.event_sites.pluck(:calendar_event_id)
        scope = if shared_ids.present?
                  Calendar::Event.where('calendar_events.site_id = ? OR calendar_events.id IN (?)', site.id, shared_ids)
                else
                  Calendar::Event.where(site_id: site.id)
                end
        @event = scope.find_by(id: params[:id])
        return not_found :event, params[:id] unless @event

        render json: @event.to_json(include: :i18ns), root: 'event'
      end

      def create
        site = get_site
        return unless site

        @event = Calendar::Event.new(event_params)
        @event.site_id = site.id

        if create_event(@event)
          render json: @event, root: 'data'
        else
          render json: { error: t('api.event_not_created', default: 'Não foi possível criar o evento'), message: @event.errors.full_messages }, status: 403
        end
      end

      def update
        site = get_site
        return unless site

        @event = Calendar::Event.where(id: params[:id], site_id: site.id).first
        return not_found :event, params[:id] unless @event

        if @event.update(event_params)
          render json: @event, root: 'data'
        else
          render json: { error: t('api.event_not_updated', default: 'Não foi possível atualizar o evento'), message: @event.errors.full_messages }, status: 403
        end
      end

      private

      def create_event(event)
        ActiveRecord::Base.transaction do
          user_id = params[:user].presence || params.dig(:event, :user)
          if user_id.blank?
            event.errors.add(:base, 'Nenhum usuario informado')
            raise ActiveRecord::Rollback
          end

          user = User.find_by(id: user_id)
          if user.blank?
            event.errors.add(:base, 'Usuario não encontrado')
            raise ActiveRecord::Rollback
          end

          event.user = user
          event.save!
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

      def event_params
        params.require(:event).permit(
          :site_id, :begin_at, :end_at, :email, :url, :kind, :slug,
          :repository_id, :text_type, :category_list,
          { i18ns_attributes: [:id, :locale_id, :name, :place, :information, :_destroy],
            related_file_ids: [] }
        )
      end
    end
  end
end
