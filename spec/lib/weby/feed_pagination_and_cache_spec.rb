# frozen_string_literal: true

require 'spec_helper'
require 'active_support/all'
require 'action_controller'
require 'action_dispatch/testing/test_request'
require 'action_dispatch/testing/test_response'
require 'pagy'
require 'responders'

RSpec.describe 'BUG-20261214-FHR7: pagination cap, /feed cache and N+1 elimination' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }
  let(:pagy_initializer) { File.join(repo_root, 'config/initializers/pagy.rb') }
  let(:elastic_helper_path) { File.join(repo_root, 'lib/weby/elastic_query_helper.rb') }
  let(:news_controller_path) { File.join(repo_root, 'vendor/engines/journal/app/controllers/journal/news_controller.rb') }
  let(:news_model_path) { File.join(repo_root, 'vendor/engines/journal/app/models/journal/news.rb') }
  let(:news_elastic_path) { File.join(repo_root, 'vendor/engines/journal/app/models/concerns/journal/news_site_elastic.rb') }
  let(:rss_builder_path) { File.join(repo_root, 'vendor/engines/journal/app/views/journal/news/index.rss.builder') }
  let(:atom_builder_path) { File.join(repo_root, 'vendor/engines/journal/app/views/journal/news/index.atom.builder') }
  let(:nginx_snippet_path) { File.join(repo_root, 'docker/nginx/feed_sitemap_cache.conf.example') }

  before do
    require elastic_helper_path
  end

  describe 'reproduction: unbounded per_page, missing cache and N+1 includes' do
    it 'sets Pagy::DEFAULT[:limit_max] to 100 in config/initializers/pagy.rb' do
      load pagy_initializer
      expect(Pagy::DEFAULT[:limit_max]).to eq(100)
      expect(Weby::Pagination::MAX_PER_PAGE).to eq(100)
    end

    it 'caps per_page in Weby::ElasticQueryHelper.normalize_pagination to MAX_PER_PAGE (100)' do
      expect(Weby::ElasticQueryHelper::MAX_PER_PAGE).to eq(100)
      expect(Weby::ElasticQueryHelper.normalize_pagination(page: 1, per_page: 50_000)).to eq([1, 100])
    end

    it 'preloads image, related_files, user and site in NewsSiteElastic and user in Journal::News.get_news_db' do
      elastic_src = File.read(news_elastic_path)
      model_src = File.read(news_model_path)

      expect(elastic_src).to match(/includes:\s*\[:categories,\s*\{?\s*news:\s*\[.*:i18ns.*:image.*:related_files.*:user.*:site.*\]\s*\}?\]/)
      expect(model_src).to match(/includes\(:categories,\s*news:\s*\[.*:image.*:related_files.*:site.*:i18ns.*:user.*\]\)/)
    end

    it 'guards nil news, @extension and news.user in index.rss.builder and index.atom.builder' do
      rss_src = File.read(rss_builder_path)
      atom_src = File.read(atom_builder_path)

      expect(rss_src).to include('next unless news')
      expect(rss_src).to include('@extension&.show_author?')
      expect(rss_src).to include('news.user&.fullname')

      expect(atom_src).to include('next unless news')
      expect(atom_src).to include('@extension&.show_author?')
      expect(atom_src).to include('news.user&.fullname')
    end

    it 'provides ready-to-use Nginx proxy_cache snippet for /feed and /sitemap.xml' do
      expect(File.exist?(nginx_snippet_path)).to be(true)
      snippet = File.read(nginx_snippet_path)
      expect(snippet).to include('proxy_cache_path')
      expect(snippet).to include('proxy_cache_lock on;')
      expect(snippet).to include('/feed')
      expect(snippet).to include('/sitemap.xml')
    end
  end

  describe 'regression: pagination clamping and Journal::NewsController#index feed caching' do
    it 'handles blank, non-positive, valid and custom max_per_page values in normalize_pagination' do
      expect(Weby::ElasticQueryHelper.normalize_pagination(page: '', per_page: '')).to eq([1, 25])
      expect(Weby::ElasticQueryHelper.normalize_pagination(page: '-2', per_page: '-10')).to eq([1, 25])
      expect(Weby::ElasticQueryHelper.normalize_pagination(page: '3', per_page: '15')).to eq([3, 15])
      expect(Weby::ElasticQueryHelper.normalize_pagination(page: '1', per_page: '100')).to eq([1, 100])
      expect(Weby::ElasticQueryHelper.normalize_pagination(page: '1', per_page: '101')).to eq([1, 100])
      expect(Weby::ElasticQueryHelper.normalize_pagination({ page: '1', per_page: '40' }, 10, 20)).to eq([1, 20])
    end

    describe 'real Journal::NewsController#index execution for RSS/Atom' do
      let(:memory_cache) { ActiveSupport::Cache::MemoryStore.new }
      let(:site_class) { Struct.new(:id, :name) }
      let(:site_a) { site_class.new(10, 'fct') }
      let(:site_b) { site_class.new(20, 'em') }

      before do
        unless defined?(Journal::ApplicationController)
          Object.const_set(:Journal, Module.new) unless defined?(Journal)
          base = Class.new(ActionController::Base) do
            before_action :verify_authenticity_token
            def verify_authenticity_token; end
            def self.choose_layout; nil; end
            def choose_layout; nil; end
            def desc_default_direction; @sort_direction = 'desc'; end
            def sort_direction; @sort_direction || 'desc'; end
            def load_extension; @extension = nil; end
            def find_news; end
            def render_404; head :not_found; end
          end
          Journal.const_set(:ApplicationController, base)
        end

        unless defined?(Journal::News)
          Journal.const_set(:News, Class.new)
        end

        unless defined?(Rails)
          Object.const_set(:Rails, Module.new)
        end

        cache_ref = memory_cache
        Rails.define_singleton_method(:cache) { cache_ref }

        require news_controller_path
      end

      def build_controller(site:, format: 'rss', query_params: {})
        controller = Journal::NewsController.new
        req = ActionDispatch::TestRequest.create
        req.env['HTTP_ACCEPT'] = format == 'atom' ? 'application/atom+xml' : 'application/rss+xml'
        res = ActionDispatch::TestResponse.new
        controller.set_request!(req)
        controller.set_response!(res)
        controller.params = ActionController::Parameters.new({ format: format }.merge(query_params))
        controller.define_singleton_method(:current_site) { site }
        controller.define_singleton_method(:render_to_string) do |options = {}|
          fmt = Array(options[:formats]).first || request.format.symbol
          "<feed site=\"#{site.name}\" count=\"#{@news_sites.size}\" format=\"#{fmt}\"/>"
        end
        controller
      end

      it 'clamps feed per_page to FEED_MAX_PER_PAGE (20), skips session cookie, sets public Cache-Control and serves cache hits with zero queries' do
        captured_params = []
        Journal::News.define_singleton_method(:get_news) do |_site, params_hash|
          captured_params << params_hash.to_unsafe_h
          Array.new(params_hash[:per_page].to_i) { :item }
        end

        expect(Journal::NewsController::FEED_MAX_PER_PAGE).to eq(20)

        c1 = build_controller(site: site_a, format: 'rss', query_params: { per_page: '99999', page: '1' })
        c1.index
        c1.response.to_a

        expect(captured_params.size).to eq(1)
        expect(captured_params.first['per_page']).to eq(20)
        expect(c1.request.session_options[:skip]).to be(true)
        expect(c1.response.headers['Cache-Control']).to include('public').and include('max-age=900')
        expect(c1.response.body).to eq('<feed site="fct" count="20" format="rss"/>')

        # Second request with identical parameters hits cache without invoking Journal::News.get_news
        c2 = build_controller(site: site_a, format: 'rss', query_params: { per_page: '99999', page: '1' })
        c2.index
        c2.response.to_a

        expect(captured_params.size).to eq(1)
        expect(c2.response.body).to eq('<feed site="fct" count="20" format="rss"/>')
        expect(c2.response.headers['Cache-Control']).to include('public').and include('max-age=900')
      end

      it 'isolates cache keys by site, format, tags and respects FEED_CACHE_TTL_SECONDS' do
        captured_sites = []
        Journal::News.define_singleton_method(:get_news) do |site, params_hash|
          captured_sites << [site.id, params_hash[:per_page].to_i]
          [:item]
        end

        prev_ttl = ENV['FEED_CACHE_TTL_SECONDS']
        begin
          ENV['FEED_CACHE_TTL_SECONDS'] = '600'

          c_rss_a = build_controller(site: site_a, format: 'rss')
          c_rss_a.index
          c_rss_a.response.to_a

          c_atom_a = build_controller(site: site_a, format: 'atom')
          c_atom_a.index
          c_atom_a.response.to_a

          c_rss_b = build_controller(site: site_b, format: 'rss')
          c_rss_b.index
          c_rss_b.response.to_a

          expect(captured_sites).to eq([[10, 10], [10, 10], [20, 10]])
          expect(c_rss_a.response.headers['Cache-Control']).to include('max-age=600')
          expect(c_rss_a.response.body).to include('site="fct"')
          expect(c_atom_a.response.body).to include('format="atom"')
          expect(c_rss_b.response.body).to include('site="em"')
        ensure
          prev_ttl.nil? ? ENV.delete('FEED_CACHE_TTL_SECONDS') : ENV['FEED_CACHE_TTL_SECONDS'] = prev_ttl
        end
      end
    end
  end
end
