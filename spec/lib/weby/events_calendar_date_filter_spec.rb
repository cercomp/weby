# frozen_string_literal: true

require 'spec_helper'
require 'time'
require 'active_support/all'

require_relative '../../../lib/weby/sort_sanitizer'

RSpec.describe 'Calendar::EventsController date range & tags filtering for /events and /calendar' do
  let(:controller_path) do
    File.expand_path('../../../vendor/engines/calendar/app/controllers/calendar/events_controller.rb', __dir__)
  end
  let(:controller_source) { File.read(controller_path) }

  # Standalone harness mirroring Calendar::EventsController#apply_date_range_filter & #parse_filter_time
  let(:filter_harness) do
    Class.new do
      attr_accessor :params

      def initialize(params = {})
        @params = params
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
    end
  end

  before { Time.zone = 'America/Sao_Paulo' }
  after { Time.zone = nil }

  describe 'date parsing across Polymer app-datepicker and ISO formats' do
    it 'parses YYYY-MM-DD, YYYY/MM/DD, YYYY/M/D, DD/MM/YYYY and full ISO timestamps' do
      h = filter_harness.new
      expect(h.parse_filter_time('2026-12-01', end_of_day: false).to_date).to eq(Date.new(2026, 12, 1))
      expect(h.parse_filter_time('2026/12/31', end_of_day: true).to_date).to eq(Date.new(2026, 12, 31))
      expect(h.parse_filter_time('2026/1/5', end_of_day: false).to_date).to eq(Date.new(2026, 1, 5))
      expect(h.parse_filter_time('16/12/2026', end_of_day: true).to_date).to eq(Date.new(2026, 12, 16))
      expect(h.parse_filter_time('2026-12-16T10:30:00-03:00', end_of_day: false).to_date).to eq(Date.new(2026, 12, 16))
    end

    it 'returns nil safely for invalid or blank date parameters without raising' do
      h = filter_harness.new
      expect(h.parse_filter_time(nil)).to be_nil
      expect(h.parse_filter_time('')).to be_nil
      expect(h.parse_filter_time('not-a-date')).to be_nil
      expect(h.parse_filter_time('2026-99-99')).to be_nil
    end
  end

  describe 'date range overlap query application' do
    it 'applies overlap SQL filter when month or day start/end params are given' do
      captured = nil
      relation = double('Relation')
      allow(relation).to receive(:where) do |sql, binds|
        captured = [sql, binds]
        relation
      end

      filter_harness.new(start: '2026/12/01', end: '2026/12/31').apply_date_range_filter(relation)

      expect(captured).not_to be_nil
      expect(captured[0]).to include('calendar_events.begin_at <= :range_end')
      expect(captured[0]).to include('COALESCE(calendar_events.end_at, calendar_events.begin_at) >= :range_start')
      expect(captured[1][:range_start]).to eq(Time.zone.local(2026, 12, 1).beginning_of_day)
      expect(captured[1][:range_end]).to eq(Time.zone.local(2026, 12, 31).end_of_day)
    end

    it 'swaps inverted start/end bounds cleanly instead of returning empty set erroneously' do
      captured = nil
      relation = double('Relation')
      allow(relation).to receive(:where) do |sql, binds|
        captured = [sql, binds]
        relation
      end

      filter_harness.new(start: '2026-12-20', end: '2026-12-10').apply_date_range_filter(relation)

      expect(captured[1][:range_start].to_date).to eq(Date.new(2026, 12, 10))
      expect(captured[1][:range_end].to_date).to eq(Date.new(2026, 12, 20))
    end
  end

  describe 'controller structure and regression guardrails' do
    it 'wires date range filter, tags filter, SortSanitizer, shared event safety and deduplicated find_event' do
      expect(controller_source).to include('events = apply_date_range_filter(events)')
      expect(controller_source).to include('events = apply_tags_filter(events)')
      expect(controller_source).to include('Weby::SortSanitizer.sanitize')
      expect(controller_source).to include('Calendar::Event.where(site_id: current_site.id)')
      expect(controller_source.scan(/def find_event\b/).size).to eq(1)
    end

    it 'does not run get_events unnecessarily on HTML index requests' do
      index_block = controller_source[/def index.*?^    end/m]
      expect(index_block).to include('format.html')
      expect(index_block).not_to match(/def index\s+desc_default_direction\s+@events = get_events/m)
    end
  end
end
