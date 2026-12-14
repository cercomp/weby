module Calendar
  module ApplicationHelper
    def google_calendar_event_url(event)
      return nil unless event&.begin_at

      canonical_url = respond_to?(:event_url) ? event_url(event) : nil
      Calendar::GoogleCalendarUrl.build(event, event_url: canonical_url)
    end
  end
end
