module Calendar
  class EventsController < Calendar::ApplicationController
    layout :choose_layout

    helper_method :sort_column
    before_action :check_current_site
    before_action :find_event, only: :show

    respond_to :html, :js, :json, :rss, :atom

    def index
      desc_default_direction

      respond_to do |format|
        format.html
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
      @events = get_events(fetch_all: true)
      render json: Calendar::Event.as_fullcalendar_json(@events).to_json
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

    def get_events(additional_params = {})
      shared_event_ids = current_site.event_sites.pluck(:calendar_event_id)

      events = scoped_site_events(shared_event_ids)
        .includes(:user, :site, i18ns: :locale)
        .where(sites: { status: 'active' })

      events = events.with_search(params[:search], 1) if params[:search].present?
      events = apply_date_range_filter(events)
      events = apply_tags_filter(events)
      events = events.upcoming if params[:upcoming].present?
      events = events.previous if params[:previous].present?

      events = events.order(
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

    def apply_date_range_filter(events)
      range_start = parse_filter_time(params[:start], end_of_day: false)
      range_end = parse_filter_time(params[:end], end_of_day: true)

      if range_start && range_end
        if range_end < range_start
          range_start, range_end = range_end.beginning_of_day, range_start.end_of_day
        end
        events.where(
          'calendar_events.begin_at <= :range_end AND COALESCE(calendar_events.end_at, calendar_events.begin_at) >= :range_start',
          range_start: range_start,
          range_end: range_end
        )
      elsif range_start
        events.where(
          'COALESCE(calendar_events.end_at, calendar_events.begin_at) >= :range_start',
          range_start: range_start
        )
      elsif range_end
        events.where('calendar_events.begin_at <= :range_end', range_end: range_end)
      else
        events
      end
    end

    def apply_tags_filter(events)
      tag_names = params[:tags].to_s.split(',').map(&:strip).reject(&:blank?)
      return events if tag_names.empty?

      tagged_event_ids = Calendar::Event.tagged_with(tag_names, any: true).pluck(:id)
      tagged_event_site_ids = current_site.event_sites.tagged_with(tag_names, any: true).pluck(:calendar_event_id)
      matching_ids = (tagged_event_ids + tagged_event_site_ids).uniq

      matching_ids.any? ? events.where(id: matching_ids) : events.none
    end

    def parse_filter_time(raw_value, end_of_day: false)
      return nil if raw_value.blank?

      str = raw_value.to_s.strip
      zone = Time.zone || Time

      parsed = if str.match?(/\A\d{4}[-\/]\d{1,2}[-\/]\d{1,2}\z/)
        year, month, day = str.split(/[-\/]/).map(&:to_i)
        zone.local(year, month, day)
      elsif str.match?(/\A\d{2}\/\d{2}\/\d{4}\z/)
        day, month, year = str.split('/').map(&:to_i)
        zone.local(year, month, day)
      else
        Time.zone ? Time.zone.parse(str) : Time.parse(str)
      end

      return nil unless parsed

      end_of_day ? parsed.end_of_day : parsed.beginning_of_day
    rescue ArgumentError, TypeError
      nil
    end

    def sort_column
      params[:sort] || 'calendar_events.created_at'
    end

    def check_current_site
      render_404 unless current_site
    end
  end
end
