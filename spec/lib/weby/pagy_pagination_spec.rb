# frozen_string_literal: true

require 'spec_helper'
require 'active_support/all'
require 'action_view'
require 'action_controller'

RSpec.describe 'Weby::Pagination (Pagy 9.4 migration)' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }
  let(:pagy_initializer) { File.join(repo_root, 'config/initializers/pagy.rb') }
  let(:app_helper_path) { File.join(repo_root, 'app/helpers/application_helper.rb') }

  before(:all) do
    require File.expand_path('../../../config/initializers/pagy.rb', __dir__)
  end

  describe 'configuration and clamping guardrails' do
    it 'sets Pagy::DEFAULT[:limit_max] = 100 and :overflow = :empty_page' do
      expect(Pagy::DEFAULT[:limit]).to eq(25)
      expect(Pagy::DEFAULT[:limit_max]).to eq(100)
      expect(Pagy::DEFAULT[:overflow]).to eq(:empty_page)
    end

    it 'clamps per_page to MAX_PER_PAGE (100) and falls back to default for non-positive values' do
      expect(Weby::Pagination.clamp_per_page(nil)).to eq(25)
      expect(Weby::Pagination.clamp_per_page('')).to eq(25)
      expect(Weby::Pagination.clamp_per_page(-5)).to eq(25)
      expect(Weby::Pagination.clamp_per_page(0)).to eq(25)
      expect(Weby::Pagination.clamp_per_page(15)).to eq(15)
      expect(Weby::Pagination.clamp_per_page(100)).to eq(100)
      expect(Weby::Pagination.clamp_per_page(50_000)).to eq(100)
    end

    it 'clamps page numbers below 1 to 1' do
      expect(Weby::Pagination.clamp_page(nil)).to eq(1)
      expect(Weby::Pagination.clamp_page('')).to eq(1)
      expect(Weby::Pagination.clamp_page(-3)).to eq(1)
      expect(Weby::Pagination.clamp_page(0)).to eq(1)
      expect(Weby::Pagination.clamp_page(4)).to eq(4)
    end
  end

  describe 'Weby::Pagination.paginate_array' do
    it 'provides full pagination metadata backed by Pagy' do
      items = (1..30).to_a
      collection = Weby::Pagination.paginate_array(items, total_count: 95).page(2).per(30)

      expect(collection).to be_a(Array)
      expect(collection.length).to eq(30)
      expect(collection.total_count).to eq(95)
      expect(collection.limit_value).to eq(30)
      expect(collection.offset_value).to eq(30)
      expect(collection.current_page).to eq(2)
      expect(collection.total_pages).to eq(4)
      expect(collection.num_pages).to eq(4)
      expect(collection.first_page?).to be(false)
      expect(collection.last_page?).to be(false)
      expect(collection.next_page).to eq(3)
      expect(collection.prev_page).to eq(1)
      expect(collection.pagy).to be_a(Pagy)
      expect(collection.pagy.count).to eq(95)
      expect(collection.pagy.pages).to eq(4)
    end

    it 'clamps huge per_page requests to 100' do
      collection = Weby::Pagination.paginate_array([1, 2, 3], total_count: 500).page(1).per(9999)
      expect(collection.limit_value).to eq(100)
      expect(collection.total_pages).to eq(5)
    end

    it 'handles empty collections safely' do
      collection = Weby::Pagination.paginate_array([], total_count: 0).page(1).per(25)
      expect(collection.total_count).to eq(0)
      expect(collection.total_pages).to eq(0)
      expect(collection.first_page?).to be(true)
      expect(collection.last_page?).to be(true)
      expect(collection.next_page).to be_nil
      expect(collection.prev_page).to be_nil
    end
  end

  describe 'Weby::Pagination::ActiveRecordExtension chaining across spawned relations' do
    let(:fake_ar_relation_class) do
      Class.new do
        include Weby::Pagination::ActiveRecordExtension

        attr_reader :limit_value, :offset_value

        def initialize(total:, limit_value: nil, offset_value: 0)
          @total = total
          @limit_value = limit_value
          @offset_value = offset_value
        end

        # Mimics ActiveRecord::Relation#limit / #offset returning a NEW relation without copying ivars
        def limit(val)
          self.class.new(total: @total, limit_value: val, offset_value: @offset_value)
        end

        def offset(val)
          self.class.new(total: @total, limit_value: @limit_value, offset_value: val)
        end

        def except(*)
          self
        end

        def references_eager_loaded_tables?
          false
        end

        def count(*)
          @total
        end
      end
    end

    it 'preserves page 2 when chaining .page(2).per(25)' do
      rel = fake_ar_relation_class.new(total: 100).page('2').per('25')
      expect(rel.current_page).to eq(2)
      expect(rel.limit_value).to eq(25)
      expect(rel.offset_value).to eq(25)
      expect(rel.total_pages).to eq(4)
      expect(rel.pagy.page).to eq(2)
    end

    it 'recomputes offset accurately when chaining .page(3).per(10)' do
      rel = fake_ar_relation_class.new(total: 100).page(3).per(10)
      expect(rel.current_page).to eq(3)
      expect(rel.limit_value).to eq(10)
      expect(rel.offset_value).to eq(20)
      expect(rel.total_pages).to eq(10)
    end

    it 'preserves limit when chaining .per(10).page(3)' do
      rel = fake_ar_relation_class.new(total: 100).per(10).page(3)
      expect(rel.current_page).to eq(3)
      expect(rel.limit_value).to eq(10)
      expect(rel.offset_value).to eq(20)
      expect(rel.total_pages).to eq(10)
    end

    it 'infers current_page from offset_value/limit_value even after relation spawn drops ivars' do
      rel = fake_ar_relation_class.new(total: 100, limit_value: 20, offset_value: 40)
      expect(rel.current_page).to eq(3)
      expect(rel.pagy.page).to eq(3)
    end

    it 'clamps per_page > 100 in ActiveRecordExtension#per' do
      rel = fake_ar_relation_class.new(total: 500).page(2).per(9999)
      expect(rel.limit_value).to eq(100)
      expect(rel.offset_value).to eq(100)
      expect(rel.current_page).to eq(2)
    end
  end

  describe 'ApplicationHelper#paginate rendering' do
    let(:helper_context) do
      ctx = ActionView::Base.empty
      helper_src = File.read(app_helper_path)
      # Extract paginate and pagination_page_url without loading Rails view environment
      method_start = helper_src.index('def paginate(')
      method_end = helper_src.index('# Generate links in order to select')
      ctx.instance_eval(helper_src[method_start...method_end], app_helper_path)

      fake_request = Struct.new(:path, :query_parameters).new('/admin/users', { 'search' => 'ana', 'per_page' => '25' })
      fake_params = ActionController::Parameters.new(search: 'ana', per_page: '25')
      translations = {
        'views.pagination.first' => '&laquo; First',
        'views.pagination.previous' => '&lsaquo; Prev',
        'views.pagination.next' => 'Next &rsaquo;',
        'views.pagination.last' => 'Last &raquo;',
        'views.pagination.truncate' => '&hellip;'
      }
      ctx.define_singleton_method(:request) { fake_request }
      ctx.define_singleton_method(:params) { fake_params }
      ctx.define_singleton_method(:t) { |key| translations.fetch(key, key) }
      ctx
    end

    it 'returns empty string for a single page' do
      col = Weby::Pagination.paginate_array((1..10).to_a, total_count: 10).page(1).per(25)
      expect(helper_context.paginate(col)).to eq('')
    end

    it 'renders Bootstrap select dropdown with data-url options when page_links: false' do
      col = Weby::Pagination.paginate_array((1..25).to_a, total_count: 75).page(2).per(25)
      html = helper_context.paginate(col, remote: true, size: :sm)

      expect(html).to include('pagination-wrapper')
      expect(html).to include('pagination pagination-sm')
      expect(html).to include('<select class="input-mini input-sm form-control">')
      expect(html).to include('selected="selected">2</option>')
      expect(html).to include('data-url="/admin/users?page=1')
      expect(html).to include('data-url="/admin/users?page=3')
      expect(html).to include('search=ana')
      expect(html).to include('data-remote="true"')
    end

    it 'renders full numbered page links, active page, gap, first/prev/next/last when page_links: true' do
      col = Weby::Pagination.paginate_array((1..25).to_a, total_count: 500).page(10).per(25)
      html = helper_context.paginate(col, page_links: true, remote: true)

      expect(html).to include('class="first"')
      expect(html).to include('class="prev"')
      expect(html).to include('class="page active"><span>10</span>')
      expect(html).to include('class="page gap disabled"')
      expect(html).to include('class="next"')
      expect(html).to include('class="last"')
      expect(html).to include('data-remote="true"')
    end
  end

  describe 'complete removal of Kaminari references in active code' do
    it 'contains no Kaminari constants or gem references in Gemfile, app/, config/initializers/ or lib/' do
      files = Dir.glob(File.join(repo_root, '{Gemfile,app/**/*.{rb,erb},config/initializers/*.rb,lib/**/*.rb,vendor/engines/**/*.{rb,erb}}'))
      offenders = files.select do |path|
        File.read(path).match?(/\bKaminari\b|gem\s+['"]kaminari['"]/)
      end
      expect(offenders).to eq([])
    end
  end
end
