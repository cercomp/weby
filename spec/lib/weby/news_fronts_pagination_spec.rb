# frozen_string_literal: true

require 'spec_helper'
require 'active_support/all'
require 'action_controller'
require 'action_dispatch/testing/test_request'
require 'action_dispatch/testing/test_response'
require 'responders'
require 'yaml'

RSpec.describe 'Journal::Admin::NewsController#fronts pagination, N+1 prevention and server-side filters' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }
  let(:app_controller_path) { File.join(repo_root, 'vendor/engines/journal/app/controllers/journal/application_controller.rb') }
  let(:admin_news_controller_path) { File.join(repo_root, 'vendor/engines/journal/app/controllers/journal/admin/news_controller.rb') }
  let(:app_helper_path) { File.join(repo_root, 'app/helpers/application_helper.rb') }
  let(:fronts_view_path) { File.join(repo_root, 'vendor/engines/journal/app/views/journal/admin/news/fronts.html.erb') }
  let(:fronts_partial_path) { File.join(repo_root, 'vendor/engines/journal/app/views/journal/admin/news/_fronts_list.html.erb') }
  let(:fronts_js_view_path) { File.join(repo_root, 'vendor/engines/journal/app/views/journal/admin/news/fronts.js.erb') }
  let(:fronts_asset_js_path) { File.join(repo_root, 'vendor/engines/journal/app/assets/javascripts/journal/admin.news.fronts.js') }
  let(:pt_br_locale_path) { File.join(repo_root, 'vendor/engines/journal/config/locales/views/admin/news/pt-BR.yml') }
  let(:en_locale_path) { File.join(repo_root, 'vendor/engines/journal/config/locales/views/admin/news/en.yml') }
  let(:migration_path) { File.join(repo_root, 'db/migrate/20261218131500_add_fronts_index_to_journal_news_sites.rb') }

  before do
    unless defined?(::ApplicationController)
      base_app_controller = Class.new(ActionController::Base) do
        def self.before_action(*); end
        def require_user; end
        def check_authorization; end
      end
      Object.const_set(:ApplicationController, base_app_controller)
    end

    unless defined?(::ApplicationHelper)
      Object.const_set(:ApplicationHelper, Module.new)
    end

    unless defined?(::ActsToToggle)
      Object.const_set(:ActsToToggle, Module.new)
    end

    unless defined?(Journal::Admin)
      Object.const_set(:Journal, Module.new) unless defined?(Journal)
      Journal.const_set(:Admin, Module.new)
    end

    require app_controller_path
    require admin_news_controller_path
  end

  describe 'real Journal::Admin::NewsController#fronts query building' do
    let(:fake_relation_class) do
      Class.new do
        attr_reader :calls, :category_count_calls

        def initialize(calls = [], category_names: %w[Ensino Pesquisa], category_count_calls: [])
          @calls = calls
          @category_names = category_names
          @category_count_calls = category_count_calls
        end

        def available_fronts
          record(:available_fronts, [])
        end

        def joins(*args)
          record(:joins, args)
        end

        def where(*args)
          record(:where, args)
        end

        def includes(*args)
          record(:includes, args)
        end

        def tagged_with(*args, **kwargs)
          record(:tagged_with, [args, kwargs])
        end

        def with_search(*args)
          record(:with_search, args)
        end

        def order(*args)
          record(:order, args)
        end

        def page(val)
          record(:page, [val])
        end

        def per(val)
          record(:per, [val])
        end

        def uniq_category_counts
          @category_count_calls << @calls.dup
          @category_names.map { |name| Struct.new(:name).new(name) }
        end

        private

        def record(method_name, payload)
          self.class.new(
            @calls + [[method_name, payload]],
            category_names: @category_names,
            category_count_calls: @category_count_calls
          )
        end
      end
    end

    def build_fronts_controller(relation:, params_hash: {}, xhr: false, default_per_page: 25)
      controller = Journal::Admin::NewsController.new
      req = ActionDispatch::TestRequest.create
      req.env['HTTP_X_REQUESTED_WITH'] = 'XMLHttpRequest' if xhr
      res = ActionDispatch::TestResponse.new
      controller.set_request!(req)
      controller.set_response!(res)
      controller.params = ActionController::Parameters.new(params_hash)
      site = Struct.new(:id, :news_sites).new(42, relation)
      controller.define_singleton_method(:current_site) { site }
      controller.define_singleton_method(:per_page_default) { default_per_page }
      controller
    end

    it 'paginates, filters active non-trashed news in SQL, eager-loads associations and sorts deterministically' do
      category_count_calls = []
      rel = fake_relation_class.new([], category_names: %w[Ensino Extensao], category_count_calls: category_count_calls)
      controller = build_fronts_controller(relation: rel, params_hash: { page: '2', per_page: '20' })

      controller.fronts
      result = controller.instance_variable_get(:@newslist)
      categories = controller.instance_variable_get(:@front_categories)

      expect(categories).to eq(%w[Ensino Extensao])
      expect(category_count_calls.size).to eq(1)
      expect(result.calls).to eq([
        [:available_fronts, []],
        [:joins, [{ news: :site }]],
        [:where, [{ sites: { status: 'active' }, journal_news: { deleted_at: nil } }]],
        [:includes, [:categories, { news: [:user, :site, { i18ns: :locale }] }]],
        [:order, [{ position: :desc, id: :desc }]],
        [:page, ['2']],
        [:per, ['20']]
      ])
    end

    it 'falls back to per_page_default when per_page param is blank' do
      rel = fake_relation_class.new
      controller = build_fronts_controller(relation: rel, params_hash: { page: '1', per_page: '' }, default_per_page: 15)

      controller.fronts
      result = controller.instance_variable_get(:@newslist)

      expect(result.calls.last).to eq([:per, [15]])
    end

    it 'applies server-side category filtering and search and ignores blank categories' do
      rel = fake_relation_class.new
      controller = build_fronts_controller(
        relation: rel,
        params_hash: { categories: ['  Ensino ', '', 'Pesquisa'], search: 'vestibular', page: '1', per_page: '25' }
      )

      controller.fronts
      result = controller.instance_variable_get(:@newslist)

      expect(result.calls).to include(
        [:tagged_with, [[%w[Ensino Pesquisa]], { on: :categories, any: true }]],
        [:with_search, ['vestibular', 1]]
      )
    end

    it 'skips uniq_category_counts query on XHR pagination/filter requests' do
      category_count_calls = []
      rel = fake_relation_class.new([], category_count_calls: category_count_calls)
      controller = build_fronts_controller(relation: rel, params_hash: { page: '3', per_page: '25' }, xhr: true)

      controller.fronts

      expect(category_count_calls).to be_empty
      expect(controller.instance_variable_get(:@front_categories)).to be_nil
    end
  end

  describe 'real Journal::ApplicationController#sort with paginated fronts' do
    let(:record_class) do
      Struct.new(:site_id, :journal_news_id, :front, :position) do
        def update_attribute(attr, value)
          self[attr] = value
          true
        end
      end
    end

    let(:in_memory_scope_class) do
      Class.new do
        attr_reader :records

        def initialize(records)
          @records = records
        end

        def front
          self.class.new(@records.select(&:front))
        end

        def where(cond, *binds)
          if cond.is_a?(Hash)
            filtered = @records.select do |rec|
              cond.all? { |k, v| rec[k].to_s == v.to_s }
            end
            self.class.new(filtered)
          elsif cond == 'position < ? AND position >= ?'
            self.class.new(@records.select { |r| r.position < binds[0] && r.position >= binds[1] })
          elsif cond == 'position < ? AND position > ?'
            self.class.new(@records.select { |r| r.position < binds[0] && r.position > binds[1] })
          elsif cond == 'position > ? AND position <= ?'
            self.class.new(@records.select { |r| r.position > binds[0] && r.position <= binds[1] })
          else
            raise "Unexpected SQL condition: #{cond.inspect}"
          end
        end

        def first
          @records.first
        end

        def update_all(sql)
          match = sql.match(/\Aposition = position \+ \((-?\d+)\)\z/)
          raise "Unexpected update_all SQL: #{sql}" unless match

          delta = match[1].to_i
          @records.each { |r| r.position += delta }
        end
      end
    end

    def run_sort(records:, params_hash:)
      scope_class = in_memory_scope_class
      fake_model = Class.new do
        define_singleton_method(:where) { |*args| scope_class.new(records).where(*args) }
      end
      stub_const('Journal::NewsSite', fake_model)

      controller = Journal::ApplicationController.new
      controller.set_request!(ActionDispatch::TestRequest.create)
      controller.set_response!(ActionDispatch::TestResponse.new)
      controller.params = ActionController::Parameters.new(params_hash)
      site = Struct.new(:id).new(10)
      controller.define_singleton_method(:current_site) { site }
      controller.sort
      controller.response
    end

    it 'reorders item moved to the end of page 1 without touching page 2 positions' do
      records = [
        record_class.new(10, 101, true, 100), # page 1
        record_class.new(10, 102, true, 99),  # page 1
        record_class.new(10, 103, true, 98),  # page 1
        record_class.new(10, 104, true, 97),  # page 2
        record_class.new(10, 105, true, 96)   # page 2
      ]

      response = run_sort(records: records, params_hash: { id_moved: '101', id_before: '103', id_after: '0' })

      expect(response.status).to eq(200)
      positions = records.each_with_object({}) { |r, h| h[r.journal_news_id] = r.position }
      expect(positions).to eq(101 => 98, 102 => 100, 103 => 99, 104 => 97, 105 => 96)
    end

    it 'reorders item moved from bottom to top on page 1 without touching page 2 positions' do
      records = [
        record_class.new(10, 101, true, 100),
        record_class.new(10, 102, true, 99),
        record_class.new(10, 103, true, 98),
        record_class.new(10, 104, true, 97)
      ]

      response = run_sort(records: records, params_hash: { id_moved: '103', id_before: '0', id_after: '101' })

      expect(response.status).to eq(200)
      positions = records.each_with_object({}) { |r, h| h[r.journal_news_id] = r.position }
      expect(positions).to eq(103 => 100, 101 => 99, 102 => 98, 104 => 97)
    end

    it 'returns 200 safely when target neighbor or moved record is missing' do
      records = [record_class.new(10, 101, true, 100)]

      response = run_sort(records: records, params_hash: { id_moved: '101', id_before: '0', id_after: '0' })

      expect(response.status).to eq(200)
      expect(records.first.position).to eq(100)
    end
  end

  describe 'views, helper, JS, locales and migration wiring' do
    it 'preserves :categories in ApplicationHelper#append_url_params' do
      helper_src = File.read(app_helper_path)
      expect(helper_src).to match(/def append_url_params.*:categories/m)
    end

    it 'renders server-side filter form and paginated fronts partial with AJAX remote links' do
      fronts_src = File.read(fronts_view_path)
      partial_src = File.read(fronts_partial_path)
      js_view_src = File.read(fronts_js_view_path)
      asset_js_src = File.read(fronts_asset_js_path)

      expect(fronts_src).to include('id: \'fronts-filter-form\'')
      expect(fronts_src).to include('select_tag "categories[]"')
      expect(fronts_src).to include('search_input params[:search]')
      expect(fronts_src).to include('render partial: "fronts_list"')

      expect(partial_src).to include('info_page @newslist')
      expect(partial_src).to include('paginate @newslist, remote: true')
      expect(partial_src).to include('per_page_links @newslist, true, :sm')
      expect(partial_src).not_to include('news_site.category_list')

      expect(js_view_src).to include("$('#fronts').html")
      expect(js_view_src).to include('window.initFrontsList')

      expect(asset_js_src).to include('window.initFrontsList')
      expect(asset_js_src).to include('submitFrontsFilter')
      expect(asset_js_src).not_to include("$('.sort_news').hide()")
    end

    it 'defines filter_category_placeholder in pt-BR and en locales' do
      pt = YAML.load_file(pt_br_locale_path)
      en = YAML.load_file(en_locale_path)

      expect(pt.dig('pt-BR', 'journal', 'admin', 'news', 'fronts', 'filter_category_placeholder')).to be_present
      expect(en.dig('en', 'journal', 'admin', 'news', 'fronts', 'filter_category_placeholder')).to be_present
    end

    it 'adds a composite index on journal_news_sites(site_id, front, position, id)' do
      migration_src = File.read(migration_path)
      expect(migration_src).to include('add_index :journal_news_sites')
      expect(migration_src).to include('[:site_id, :front, :position, :id]')
    end
  end
end
