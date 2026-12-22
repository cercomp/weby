require 'uri'

module Calendar
  class GoogleCalendarUrl
    BASE_URL = 'https://calendar.google.com/calendar/render'.freeze
    DEFAULT_DURATION_SECONDS = 3600
    MAX_DETAILS_LENGTH = 800

    def self.build(event, event_url: nil)
      return nil if event.nil? || event.begin_at.nil?

      start_time = event.begin_at.utc
      end_time = resolve_end_time(start_time, event.end_at)

      params = {
        'action' => 'TEMPLATE',
        'text' => event.name.to_s.strip,
        'dates' => "#{format_utc(start_time)}/#{format_utc(end_time)}"
      }

      details = build_details(event, event_url)
      params['details'] = details unless details.empty?

      location = event.place.to_s.strip
      params['location'] = location unless location.empty?

      "#{BASE_URL}?#{URI.encode_www_form(params)}"
    end

    def self.resolve_end_time(start_time, raw_end_at)
      if raw_end_at && raw_end_at.utc > start_time
        raw_end_at.utc
      else
        start_time + DEFAULT_DURATION_SECONDS
      end
    end

    def self.format_utc(time)
      time.strftime('%Y%m%dT%H%M%SZ')
    end

    def self.build_details(event, event_url)
      plain_text = strip_html(event.information)
      if plain_text.length > MAX_DETAILS_LENGTH
        plain_text = "#{plain_text[0, MAX_DETAILS_LENGTH - 3].rstrip}..."
      end

      parts = []
      parts << plain_text unless plain_text.empty?
      if event_url.present?
        parts << event_url.to_s.strip
      elsif safe_http_url(event.url)
        parts << event.url.to_s.strip
      end
      parts.join("\n\n")
    end

    def self.strip_html(raw_html)
      return '' if raw_html.nil?

      text = raw_html.to_s
      if defined?(ActionView::Base) && ActionView::Base.respond_to?(:full_sanitizer)
        text = ActionView::Base.full_sanitizer.sanitize(text)
      else
        text = text.gsub(/<[^>]*>/, ' ')
      end
      text.gsub(/\s+/, ' ').strip
    end

    def self.safe_http_url(url)
      return nil if url.nil?

      str = url.to_s.strip
      return nil if str.empty?

      uri = URI.parse(str)
      %w[http https].include?(uri.scheme) ? str : nil
    rescue URI::InvalidURIError
      nil
    end
  end
end
