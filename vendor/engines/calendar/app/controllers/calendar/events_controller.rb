module Calendar
  class EventsController < Calendar::ApplicationController
    layout :choose_layout

    MAX_CALENDAR_RANGE_DAYS = 93
    MAX_CALENDAR_EVENTS = 500

    helper_method :sort_column
    before_action :check_current_site
    before_action :find_event, only: :show

    respond_to :html, :js, :json, :rss, :atom

    def index
      desc_default_direction

      respond_to do |format|
        format.html do
          @initial_filters = {
            month: params[:month].to_s.strip,
            day: params[:day].to_s.strip,
            start: params[:start].to_s.strip,
            end: params[:end].to_s.strip,
            search: params[:search].to_s.strip,
            kind: Calendar::Event::EVENT_TYPES.include?(params[:kind].to_s) ? params[:kind].to_s : '',
            tags: params[:tags].to_s.strip,
            view: %w[calendar list].include?(params[:view].to_s) ? params[:view].to_s : 'calendar'
          }
          @available_kinds = Calendar::Event::EVENT_TYPES
        end
        format.js { @events = get_events }
        format.rss do
          @events = get_events
          render layout: false, content_type: Mime[:xml]
        end
        format.atom do
          @events = get_events
          render layout: false, content_type: Mime[:xml]
        end
        format.json do
          @events = get_events
          render json: @events, root: 'events', meta: { total: @events.total_count }
        end
      end
    end

    def calendar
      range_start, range_end = parse_calendar_range(params[:start], params[:end])
      @events = get_calendar_events(range_start, range_end)

      render json: Calendar::Event.as_fullcalendar_json(
        @events,
        false,
        base_url: request.base_url,
        site: current_site
      ).to_json
    end

    def show
      if @event.site_id != current_site.id
        original_site = @event.site
        original_event_url = event_url(@event, subdomain: original_site.name)
        redirect_to original_event_url, status: :moved_permanently
        return
      end

      if request.path != event_path(@event)
        redirect_to event_path(@event), status: :moved_permanently
        return
      end
    end

    private

    def find_event
      shared_event_ids = current_site.event_sites.pluck(:calendar_event_id)
      scope = scoped_site_events(shared_event_ids)
      @event = if params[:id].to_s.match?(/\A\d+(?:-|\z)/)
        scope.find_by(id: params[:id])
      else
        scope.find_by(slug: params[:id])
      end

      raise ActiveRecord::RecordNotFound unless @event
    end

    def scoped_site_events(shared_event_ids)
      if shared_event_ids.present?
        Calendar::Event.where(
          'calendar_events.id IN (?) OR calendar_events.site_id = ?',
          shared_event_ids,
          current_site.id
        )
      else
        Calendar::Event.where(site_id: current_site.id)
      end
    end

    def base_events_relation
      shared_event_ids = current_site.event_sites.pluck(:calendar_event_id)

      events = scoped_site_events(shared_event_ids)
        .includes(:user, :site, :categories, { event_sites: :categories }, i18ns: :locale)
        .where(sites: { status: 'active' })

      events = events.with_search(params[:search], 1) if params[:search].present?

      if params[:kind].present? && Calendar::Event::EVENT_TYPES.include?(params[:kind].to_s)
        events = events.where(kind: params[:kind].to_s)
      end

      tag_names = params[:tags].to_s.split(',').map(&:strip).reject(&:blank?)
      if tag_names.any?
        tagged_event_ids = Calendar::Event.tagged_with(tag_names, any: true).pluck(:id)
        tagged_event_site_ids = current_site.event_sites.tagged_with(tag_names, any: true).pluck(:calendar_event_id)
        matching_ids = (tagged_event_ids + tagged_event_site_ids).uniq
        events = matching_ids.any? ? events.where(id: matching_ids) : events.none
      end

      events
    end

    def get_calendar_events(range_start, range_end)
      base_events_relation
        .where(
          'calendar_events.begin_at <= :range_end AND COALESCE(calendar_events.end_at, calendar_events.begin_at) >= :range_start',
          range_start: range_start.beginning_of_day,
          range_end: range_end.end_of_day
        )
        .order('calendar_events.begin_at ASC, calendar_events.id ASC')
        .limit(MAX_CALENDAR_EVENTS)
    end

    def get_events(additional_params = {})
      events = base_events_relation.order(
        Weby::SortSanitizer.sanitize(
          sort_column,
          sort_direction,
          allowed: Calendar::Event::ALLOWED_SORT_COLUMNS,
          default_column: 'calendar_events.created_at',
          default_direction: 'desc'
        )
      )

      unless additional_params[:fetch_all]
        events = events.page(params[:page]).per(params[:per_page])
      end

      events
    end

    def parse_calendar_range(raw_start, raw_end)
      today = Time.zone ? Time.zone.today : Date.today
      start_date = parse_date_param(raw_start)
      end_date = parse_date_param(raw_end)

      if start_date.nil? && end_date.nil?
        start_date = today.beginning_of_month
        end_date = today.end_of_month
      elsif start_date && end_date.nil?
        end_date = start_date.end_of_month
      elsif start_date.nil? && end_date
        start_date = end_date.beginning_of_month
      end

      if end_date < start_date
        end_date = start_date.end_of_month
      end

      if (end_date - start_date).to_i > MAX_CALENDAR_RANGE_DAYS
        end_date = start_date + MAX_CALENDAR_RANGE_DAYS
      end

      [start_date, end_date]
    end

    def parse_date_param(value)
      return nil if value.blank?

      Date.iso8601(value.to_s.strip[0, 10])
    rescue ArgumentError
      begin
        parsed = Time.zone ? Time.zone.parse(value.to_s) : Time.parse(value.to_s)
        parsed&.to_date
      rescue ArgumentError, TypeError
        nil
      end
    end

    def sort_column
      params[:sort] || 'calendar_events.created_at'
    end

    def check_current_site
      render_404 unless current_site
    end
  end
end
