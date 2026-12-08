# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Weby::ElasticQueryHelper do
  describe '.execute_search' do
    it 'forwards options as Ruby 3 keyword arguments instead of positional term' do
      captured = nil
      fake_model = Class.new do
        define_singleton_method(:name) { 'FakeSearchModel' }
        define_singleton_method(:search) do |term = '*', **options|
          captured = { term: term, options: options }
          [:ok]
        end
      end

      opts = { body: { query: { match_all: {} } }, includes: [:i18ns], page: 1, per_page: 25 }
      result = described_class.execute_search(fake_model, opts)

      expect(result).to eq([:ok])
      expect(captured[:term]).to eq('*')
      expect(captured[:options]).to eq(opts)
    end

    it 'retries without :sort using keyword arguments when Searchkick::InvalidQueryError is raised' do
      calls = []
      fake_model = Class.new do
        define_singleton_method(:name) { 'FakeSearchModel' }
        define_singleton_method(:search) do |term = '*', **options|
          calls << { term: term, options: options }
          raise Searchkick::InvalidQueryError, '[400] illegal_argument_exception' if calls.size == 1

          [:retried]
        end
      end

      opts = { body: { query: { match_all: {} }, sort: [{ created_at: 'desc' }] }, page: 1, per_page: 25 }
      result = described_class.execute_search(fake_model, opts)

      expect(result).to eq([:retried])
      expect(calls.size).to eq(2)
      expect(calls[0][:term]).to eq('*')
      expect(calls[0][:options][:body]).to have_key(:sort)
      expect(calls[1][:term]).to eq('*')
      expect(calls[1][:options][:body]).not_to have_key(:sort)
    end
  end

  describe '.normalize_pagination' do
    it 'falls back to page 1 and default per_page when blank or non-positive' do
      expect(described_class.normalize_pagination(page: '', per_page: '')).to eq([1, described_class::DEFAULT_PER_PAGE])
      expect(described_class.normalize_pagination(page: nil, per_page: '0')).to eq([1, described_class::DEFAULT_PER_PAGE])
      expect(described_class.normalize_pagination(page: '2', per_page: '10')).to eq([2, 10])
    end
  end

  describe '.with_db_fallback' do
    it 'returns nil and logs warning on Searchkick or transport errors' do
      expect(Rails.logger).to receive(:warn).with(/Falling back to DB for Page\.get_pages/)
      result = described_class.with_db_fallback('Page.get_pages') do
        raise Searchkick::MissingIndexError, 'Index missing'
      end
      expect(result).to be_nil
    end

    it 'does not swallow unrelated programming errors' do
      expect do
        described_class.with_db_fallback('Page.get_pages') { raise NoMethodError, 'boom' }
      end.to raise_error(NoMethodError, 'boom')
    end
  end

  describe 'DB fallback integration on Page, Journal::News and Calendar::Event' do
    let(:locale) { Locale.first || create(:locale, name: 'pt-BR') }
    let(:site) { create(:site, locales: [locale]) }
    let(:search_params) do
      ActionController::Parameters.new(
        utf8: '✓',
        search: 'teste',
        sort: '',
        direction: '',
        tags: '',
        page: '1',
        per_page: '25'
      )
    end

    around do |example|
      prev = ENV['ELASTICSEARCH_URL']
      ENV['ELASTICSEARCH_URL'] = 'http://127.0.0.1:9200'
      example.run
    ensure
      ENV['ELASTICSEARCH_URL'] = prev
    end

    it 'falls back to SQL queries when Elasticsearch raises an error' do
      allow(Page).to receive(:get_pages_es).and_raise(Faraday::ConnectionFailed.new('refused'))
      allow(Journal::News).to receive(:get_news_es).and_raise(Searchkick::MissingIndexError, 'Index missing')
      allow(Calendar::Event).to receive(:get_events_es).and_raise(Searchkick::InvalidQueryError, '[400] bad query')

      expect(Page.get_pages(site, search_params.merge(sort_column: 'pages.created_at', sort_direction: 'desc')).to_a).to eq([])
      expect(Journal::News.get_news(site, search_params.merge(sort_column: 'journal_news.created_at', sort_direction: 'desc')).to_a).to eq([])
      expect(Calendar::Event.get_events(site, search_params.merge(sort_column: 'calendar_events.created_at', sort_direction: 'desc')).to_a).to eq([])
    end
  end
end
