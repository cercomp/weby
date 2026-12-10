# frozen_string_literal: true

require 'active_support/all'
require 'searchkick'
require File.expand_path('../../../lib/weby/elastic_query_helper', __dir__)

RSpec.describe 'Journal::News Elasticsearch reindex synchronization (BUG-20261210-SLFH)' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }

  before(:all) do
    @recorded_callbacks = { after_commit: [], after_trash: [], after_untrash: [] }
    callbacks_ref = @recorded_callbacks

    unless defined?(::Rails)
      logger_stub = Class.new do
        attr_reader :warnings

        def initialize
          @warnings = []
        end

        def warn(msg)
          @warnings << msg
        end
      end.new

      rails_mod = Module.new
      rails_mod.define_singleton_method(:logger) { logger_stub }
      Object.const_set(:Rails, rails_mod)
    end

    Object.const_set(:Trashable, Module.new) unless defined?(::Trashable)
    Object.const_set(:OwnRepository, Module.new) unless defined?(::OwnRepository)
    Object.const_set(:HasSlug, Module.new) unless defined?(::HasSlug)
    Object.const_set(:Journal, Module.new) unless defined?(::Journal)

    unless defined?(::Journal::ApplicationRecord)
      base_class = Class.new do
        attr_accessor :id

        def self.weby_content_i18n(*); end
        def self.belongs_to(*); end
        def self.has_many(*); end
        def self.has_one(*); end
        def self.validates(*); end
        def self.validate(*); end
        def self.scope(*); end
        def self.accepts_nested_attributes_for(*); end

        define_singleton_method(:after_commit) do |method_name, **opts|
          callbacks_ref[:after_commit] << [method_name, opts]
        end

        define_singleton_method(:after_trash) do |method_name, **opts|
          callbacks_ref[:after_trash] << [method_name, opts]
        end

        define_singleton_method(:after_untrash) do |method_name, **opts|
          callbacks_ref[:after_untrash] << [method_name, opts]
        end
      end
      Journal.const_set(:ApplicationRecord, base_class)
    end

    unless defined?(::Journal::NewsSite)
      Journal.const_set(:NewsSite, Class.new)
    end

    load File.expand_path('../../../vendor/engines/journal/app/models/journal/news.rb', __dir__)
    load File.expand_path('../../../vendor/engines/journal/app/models/concerns/journal/news_site_elastic.rb', __dir__)
    load File.expand_path('../../../app/models/concerns/page_elastic.rb', __dir__)
    load File.expand_path('../../../vendor/engines/calendar/app/models/concerns/calendar/event_elastic.rb', __dir__)
  end

  before(:each) do
    Rails.logger.warnings.clear if Rails.logger.respond_to?(:warnings)
  end

  describe 'Callback registration in Journal::News' do
    it 'registers after_commit :reindex_news_sites on update (unless previously_new_record?) instead of after_trash/after_untrash' do
      expect(@recorded_callbacks[:after_commit]).to include(
        [:reindex_news_sites, { on: :update, unless: :previously_new_record? }]
      )
      expect(@recorded_callbacks[:after_trash]).to be_empty
      expect(@recorded_callbacks[:after_untrash]).to be_empty
    end
  end

  describe '#reindex_news_sites behavior' do
    let(:news) do
      n = Journal::News.new
      n.id = 206_848
      n
    end

    let(:fake_index) do
      Class.new do
        attr_reader :indexed, :deleted

        def initialize
          @indexed = []
          @deleted = []
        end

        def bulk_index(records)
          @indexed.concat(records)
        end

        def bulk_delete(records)
          @deleted.concat(records)
        end
      end.new
    end

    def stub_news_sites_batch(records, index: fake_index)
      relation = Object.new
      relation.define_singleton_method(:where) { |conds| @where_conds = conds; self }
      relation.define_singleton_method(:where_conds) { @where_conds }
      relation.define_singleton_method(:find_in_batches) do |batch_size: 200, &blk|
        records.each_slice(batch_size) { |slice| blk.call(slice) }
      end

      allow(Journal::NewsSite).to receive(:respond_to?).and_call_original
      allow(Journal::NewsSite).to receive(:respond_to?).with(:searchkick_index).and_return(true)
      allow(Journal::NewsSite).to receive(:searchkick_index).and_return(index)
      allow(Journal::NewsSite).to receive(:search_import).and_return(relation)
      relation
    end

    it 'bulk-indexes all news_sites (owner + shared) when published/updated' do
      ns_owner = double('NewsSiteOwner', id: 211_273, should_index?: true)
      ns_shared = double('NewsSiteShared', id: 211_274, should_index?: true)
      relation = stub_news_sites_batch([ns_owner, ns_shared])

      allow(Searchkick).to receive(:callbacks?).and_return(true)

      news.send(:reindex_news_sites)

      expect(relation.where_conds).to eq(journal_news_id: 206_848)
      expect(fake_index.indexed).to eq([ns_owner, ns_shared])
      expect(fake_index.deleted).to be_empty
    end

    it 'bulk-deletes all news_sites (owner + shared) when news is trashed (should_index? == false)' do
      ns_owner = double('NewsSiteOwner', id: 211_273, should_index?: false)
      ns_shared = double('NewsSiteShared', id: 211_274, should_index?: false)
      stub_news_sites_batch([ns_owner, ns_shared])

      allow(Searchkick).to receive(:callbacks?).and_return(true)

      news.send(:reindex_news_sites)

      expect(fake_index.indexed).to be_empty
      expect(fake_index.deleted).to eq([ns_owner, ns_shared])
    end

    it 'skips reindex when Searchkick.callbacks? is false' do
      allow(Searchkick).to receive(:callbacks?).and_return(false)
      expect(Journal::NewsSite).not_to receive(:search_import)

      news.send(:reindex_news_sites)
    end

    it 'skips reindex when Journal::NewsSite does not respond to searchkick_index (ELASTICSEARCH_URL unset)' do
      allow(Searchkick).to receive(:callbacks?).and_return(true)
      allow(Journal::NewsSite).to receive(:respond_to?).and_call_original
      allow(Journal::NewsSite).to receive(:respond_to?).with(:searchkick_index).and_return(false)
      expect(Journal::NewsSite).not_to receive(:search_import)

      news.send(:reindex_news_sites)
    end

    it 'rescues transient Elasticsearch/network errors and logs a warning without failing the save' do
      failing_index = Object.new
      failing_index.define_singleton_method(:bulk_index) { |_records| raise Errno::ECONNREFUSED, 'ES down' }
      stub_news_sites_batch([double('NewsSite', id: 211_273, should_index?: true)], index: failing_index)
      allow(Searchkick).to receive(:callbacks?).and_return(true)

      expect { news.send(:reindex_news_sites) }.not_to raise_error
      expect(Rails.logger.warnings.last).to include('news_id=206848')
      expect(Rails.logger.warnings.last).to include('Errno::ECONNREFUSED')
    end

    it 'does not swallow unexpected programming errors' do
      broken_index = Object.new
      broken_index.define_singleton_method(:bulk_index) { |_records| raise ArgumentError, 'bad payload' }
      stub_news_sites_batch([double('NewsSite', id: 211_273, should_index?: true)], index: broken_index)
      allow(Searchkick).to receive(:callbacks?).and_return(true)

      expect { news.send(:reindex_news_sites) }.to raise_error(ArgumentError, 'bad payload')
    end
  end

  describe 'Safe navigation for nil user in Elastic concerns search_data' do
    let(:i18n_stub) { Struct.new(:title, :summary, :text, :name, :place, :information).new('Titulo', 'Resumo', 'Texto', 'Evento', 'Local', 'Info') }

    it 'Journal::NewsSiteElastic#search_data tolerates news.user == nil' do
      klass = Class.new do
        def self.searchkick(*); end
        def self.scope(*); end
        include Journal::NewsSiteElastic
        attr_accessor :site_id, :news, :categories, :front, :created_at, :updated_at
      end

      news_obj = Struct.new(:id, :site_id, :created_at, :updated_at, :date_begin_at, :date_end_at, :status, :user_id, :user) do
        def i18n_in(_locale); nil; end
      end.new(206_848, 1, Time.now, Time.now, Time.now, nil, 'published', nil, nil)

      ns = klass.new
      ns.site_id = 1
      ns.news = news_obj
      ns.categories = []
      ns.front = true
      ns.created_at = Time.now
      ns.updated_at = Time.now

      expect { ns.search_data }.not_to raise_error
      expect(ns.search_data[:user_name]).to be_nil
      expect(ns.search_data[:status]).to eq('published')
    end

    it 'PageElastic#search_data tolerates user == nil' do
      klass = Class.new do
        def self.searchkick(*); end
        def self.scope(*); end
        include PageElastic
        attr_accessor :id, :site_id, :created_at, :updated_at, :user_id, :user
        def publish?; true; end
        def i18n_in(_locale); nil; end
      end

      page = klass.new
      page.id = 10
      page.site_id = 1
      page.created_at = Time.now
      page.updated_at = Time.now
      page.user = nil

      expect { page.search_data }.not_to raise_error
      expect(page.search_data[:user_name]).to be_nil
    end

    it 'Calendar::EventElastic#search_data tolerates user == nil' do
      klass = Class.new do
        def self.searchkick(*); end
        def self.scope(*); end
        include Calendar::EventElastic
        attr_accessor :id, :site_id, :categories, :created_at, :updated_at, :begin_at, :end_at, :kind, :user_id, :user
        def i18n_in(_locale); nil; end
      end

      event = klass.new
      event.id = 20
      event.site_id = 1
      event.categories = []
      event.created_at = Time.now
      event.updated_at = Time.now
      event.begin_at = Time.now
      event.end_at = nil
      event.kind = 'regional'
      event.user = nil

      expect { event.search_data }.not_to raise_error
      expect(event.search_data[:user_name]).to be_nil
    end
  end
end
