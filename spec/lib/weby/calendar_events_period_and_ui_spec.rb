require 'spec_helper'
require 'date'
require 'time'
require 'json'
require 'uri'
require 'sassc'
require 'terser'
require 'active_support/core_ext/object/blank'
require 'active_support/core_ext/date/calculations'
require 'active_support/core_ext/time/calculations'
require 'active_support/core_ext/numeric/time'

require_relative '../../../lib/weby/sort_sanitizer'
require_relative '../../../vendor/engines/calendar/lib/calendar/google_calendar_url'

RSpec.describe 'Modern Calendar Events (period filtering, Google Calendar & assets)' do
  let(:event_struct) do
    Struct.new(:id, :name, :begin_at, :end_at, :place, :information, :url, :kind, keyword_init: true)
  end

  describe Calendar::GoogleCalendarUrl do
    it 'builds a valid Google Calendar template URL with UTC dates, place, stripped details and canonical URL' do
      ev = event_struct.new(
        id: 42,
        name: 'Congresso de Pesquisa UFG',
        begin_at: Time.utc(2026, 12, 14, 17, 0, 0),
        end_at: Time.utc(2026, 12, 14, 20, 30, 0),
        place: 'Centro de Eventos Prof. Ricardo Freua Bufáiçal',
        information: '<p>Evento <strong>aberto</strong> à comunidade acadêmica.</p>',
        url: 'https://ufg.br/congresso'
      )

      link = described_class.build(ev, event_url: 'https://ufg.br/e/42-congresso')
      uri = URI.parse(link)
      query = URI.decode_www_form(uri.query).to_h

      expect(uri.host).to eq('calendar.google.com')
      expect(uri.path).to eq('/calendar/render')
      expect(query['action']).to eq('TEMPLATE')
      expect(query['text']).to eq('Congresso de Pesquisa UFG')
      expect(query['dates']).to eq('20261214T170000Z/20261214T203000Z')
      expect(query['location']).to eq('Centro de Eventos Prof. Ricardo Freua Bufáiçal')
      expect(query['details']).to include('Evento aberto à comunidade acadêmica.')
      expect(query['details']).to include('https://ufg.br/e/42-congresso')
      expect(query['details']).not_to include('<strong>')
    end

    it 'defaults end_at to +1 hour when end_at is missing or before begin_at' do
      start_time = Time.utc(2026, 12, 20, 12, 0, 0)
      ev_missing_end = event_struct.new(name: 'Palestra', begin_at: start_time, end_at: nil)
      ev_inverted_end = event_struct.new(name: 'Palestra', begin_at: start_time, end_at: start_time - 3600)

      [ev_missing_end, ev_inverted_end].each do |ev|
        query = URI.decode_www_form(URI.parse(described_class.build(ev)).query).to_h
        expect(query['dates']).to eq('20261220T120000Z/20261220T130000Z')
      end
    end

    it 'returns nil when begin_at is nil' do
      ev = event_struct.new(name: 'Sem data', begin_at: nil)
      expect(described_class.build(ev)).to be_nil
    end

    it 'rejects unsafe schemes in safe_http_url' do
      expect(described_class.safe_http_url('javascript:alert(1)')).to be_nil
      expect(described_class.safe_http_url('data:text/html,hi')).to be_nil
      expect(described_class.safe_http_url('https://ufg.br/evento')).to eq('https://ufg.br/evento')
    end
  end

  describe 'Calendar::EventsController period range parsing & guardrails' do
    let(:controller_source) do
      File.read(File.expand_path('../../../vendor/engines/calendar/app/controllers/calendar/events_controller.rb', __dir__))
    end

    # Minimal isolated harness reproducing parse_calendar_range logic from Calendar::EventsController
    let(:range_parser) do
      klass = Class.new do
        const_set(:MAX_CALENDAR_RANGE_DAYS, 93)

        def parse_calendar_range(raw_start, raw_end)
          today = Date.new(2026, 12, 14)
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

          end_date = start_date.end_of_month if end_date < start_date
          end_date = start_date + self.class::MAX_CALENDAR_RANGE_DAYS if (end_date - start_date).to_i > self.class::MAX_CALENDAR_RANGE_DAYS

          [start_date, end_date]
        end

        def parse_date_param(value)
          return nil if value.blank?
          Date.iso8601(value.to_s.strip[0, 10])
        rescue ArgumentError
          nil
        end
      end
      klass.new
    end

    it 'defaults to the current month when start and end are absent or invalid' do
      expect(range_parser.parse_calendar_range(nil, nil)).to eq([Date.new(2026, 12, 1), Date.new(2026, 12, 31)])
      expect(range_parser.parse_calendar_range('invalid', 'bad')).to eq([Date.new(2026, 12, 1), Date.new(2026, 12, 31)])
    end

    it 'clamps ranges larger than MAX_CALENDAR_RANGE_DAYS to protect RAM/DB' do
      start_date, end_date = range_parser.parse_calendar_range('2020-01-01', '2026-12-31')
      expect(start_date).to eq(Date.new(2020, 1, 1))
      expect((end_date - start_date).to_i).to eq(93)
    end

    it 'handles inverted ranges safely by defaulting end_date to end_of_month' do
      start_date, end_date = range_parser.parse_calendar_range('2026-11-15', '2026-10-01')
      expect(start_date).to eq(Date.new(2026, 11, 15))
      expect(end_date).to eq(Date.new(2026, 11, 30))
    end

    it 'enforces period filtering, MAX_CALENDAR_EVENTS limit, SortSanitizer, and removes fetch_all from #calendar' do
      expect(controller_source).not_to include('get_events(fetch_all: true)')
      expect(controller_source).to include('MAX_CALENDAR_RANGE_DAYS = 93')
      expect(controller_source).to include('MAX_CALENDAR_EVENTS = 500')
      expect(controller_source).to include('calendar_events.begin_at <= :range_end AND COALESCE(calendar_events.end_at, calendar_events.begin_at) >= :range_start')
      expect(controller_source).to include('Weby::SortSanitizer.sanitize')
      expect(controller_source).to include('.limit(MAX_CALENDAR_EVENTS)')
      expect(controller_source.scan(/def find_event\b/).size).to eq(1)
    end

    it 'does not query events unnecessarily on HTML format of #index' do
      index_block = controller_source[/def index.*?^    end/m]
      html_block = index_block[/format\.html do.*?^        end/m]
      expect(html_block).not_to include('get_events')
    end
  end

  describe 'Calendar UI views, SCSS compilation, JS minification and High-Contrast themes' do
    let(:index_view) do
      File.read(File.expand_path('../../../vendor/engines/calendar/app/views/calendar/events/index.html.erb', __dir__))
    end
    let(:show_view) do
      File.read(File.expand_path('../../../vendor/engines/calendar/app/views/calendar/events/show.html.erb', __dir__))
    end
    let(:scss_path) do
      File.expand_path('../../../vendor/engines/calendar/app/assets/stylesheets/calendar/events_calendar.scss', __dir__)
    end
    let(:js_path) do
      File.expand_path('../../../vendor/engines/calendar/app/assets/javascripts/calendar/events_calendar.js', __dir__)
    end

    it 'replaces legacy Polymer/CDN ufg-eventos with the native responsive calendar container and date-range controls' do
      expect(index_view).not_to include('ufg-eventos')
      expect(index_view).not_to include('webcomponentsjs')
      expect(index_view).not_to include('cercomp.github.io')
      expect(index_view).to include('data-weby-events-calendar')
      expect(index_view).to include('calendar_path')
      expect(index_view).to include('data-wec-range-toggle')
      expect(index_view).to include('data-wec-range-start')
      expect(index_view).to include('data-wec-range-end')
    end

    it 'adds the Google Calendar action button to the event detail view' do
      expect(show_view).to include('google_calendar_event_url(@event)')
      expect(show_view).to include('weby-google-calendar-btn')
      expect(show_view).to include('rel: \'noopener noreferrer\'')
    end

    it 'compiles events_calendar.scss cleanly with SassC and includes mobile breakpoints and range styles' do
      css = SassC::Engine.new(File.read(scss_path), syntax: :scss).render
      expect(css).to include('.weby-events-calendar')
      expect(css).to include('overflow-x: clip')
      expect(css).to include('@media (max-width: 959px)')
      expect(css).to include('@media (max-width: 640px)')
      expect(css).to include('@media (max-width: 359px)')
      expect(css).to include('.weby-google-calendar-btn')
      expect(css).to include('.wec-range-bar')
      expect(css).to include('.is-in-range')
    end

    it 'minifies events_calendar.js cleanly with Terser (production precompile check)' do
      minified = Terser.compile(File.read(js_path))
      expect(minified).to be_a(String)
      expect(minified.length).to be > 1000
      expect(minified).to include('google_calendar_url')
      expect(minified).to include('data-wec-range-start')
    end

    it 'provides high-contrast overrides for .weby-events-calendar in all institutional contrast themes' do
      %w[
        lib/weby/themes/ufg2/assets/stylesheets/ufg2_contrast.scss
        lib/weby/themes/level2/assets/stylesheets/level2_contrast.scss
        lib/weby/themes/level3/assets/stylesheets/level3_contrast.scss
        lib/weby/themes/alternative/assets/stylesheets/alternative_contrast.scss
      ].each do |rel_path|
        content = File.read(File.expand_path("../../../#{rel_path}", __dir__))
        expect(content).to include('.weby-events-calendar'), "Expected high-contrast tokens in #{rel_path}"
        expect(content).to include('.weby-google-calendar-btn'), "Expected high-contrast button style in #{rel_path}"
      end
    end
  end
end
