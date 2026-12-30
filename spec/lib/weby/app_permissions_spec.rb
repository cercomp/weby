# frozen_string_literal: true

require 'ostruct'
require 'weby/api_catalog'

# Minimal ActiveRecord::Base stub for isolated --network none testing
unless defined?(ApplicationRecord)
  class ApplicationRecord
    attr_accessor :name, :code, :active, :api_token, :permissions, :all_sites, :allowed_site_ids, :created_site_id

    def self.validates(*); end
    def self.has_secure_token(*); end
    def self.before_validation(*); end
    def self.scope(*); end

    def initialize(attrs = {})
      @active = true
      @permissions = []
      @all_sites = false
      @allowed_site_ids = []
      attrs.each { |k, v| public_send("#{k}=", v) }
    end
  end
end

require_relative '../../../app/models/app'

RSpec.describe 'App API Permissions' do
  describe 'catalog consistency' do
    it 'covers every App Token endpoint in Weby::APICatalog' do
      catalog_keys = Weby::APICatalog.all
        .select { |ep| ep[:auth] == 'App Token' }
        .map do |ep|
          ctrl, action = ep[:controller].to_s.split('#')
          "#{ctrl.split('/').last}:#{action}"
        end

      expect(catalog_keys).not_to be_empty
      expect(App::ALL_PERMISSION_KEYS).to match_array(catalog_keys.uniq)
    end
  end

  describe '.sanitize_permissions' do
    it 'filters out unknown permissions and deduplicates' do
      result = App.sanitize_permissions(['sites:index', 'invalid:action', ' sites:index ', 'pages:create'])
      expect(result).to eq(%w[sites:index pages:create])
    end

    it 'filters strictly by scope when scope is provided' do
      input = %w[sites:index users:find pages:create menu_items:update]
      expect(App.sanitize_permissions(input, scope: 'global')).to eq(%w[sites:index users:find])
      expect(App.sanitize_permissions(input, scope: 'site')).to eq(%w[pages:create menu_items:update])
    end
  end

  describe '.sanitize_site_ids' do
    it 'keeps only positive unique integer IDs' do
      expect(App.sanitize_site_ids(['1', 2, '0', -5, '', nil, '2', 'abc'])).to eq([1, 2])
    end
  end

  describe '#allowed_for?' do
    it 'denies all requests when app is inactive' do
      app = App.new(active: false, all_sites: true, permissions: App::ALL_PERMISSION_KEYS)
      expect(app.allowed_for?('sites:index')).to be(false)
      expect(app.allowed_for?('pages:create', site_id: 1)).to be(false)
    end

    it 'denies requests when permission list is empty (fail-closed)' do
      app = App.new(active: true, all_sites: true, permissions: [])
      expect(app.allowed_for?('sites:index')).to be(false)
      expect(app.allowed_for?('pages:create', site_id: 1)).to be(false)
    end

    it 'allows global permission when granted' do
      app = App.new(active: true, permissions: %w[sites:index locales:index])
      expect(app.allowed_for?('sites:index')).to be(true)
      expect(app.allowed_for?('locales:index')).to be(true)
      expect(app.allowed_for?('sites:destroy')).to be(false)
    end

    it 'enforces allowed_site_ids for site-scoped permissions when all_sites is false' do
      app = App.new(active: true, all_sites: false, allowed_site_ids: [10, 20], permissions: %w[pages:create])
      expect(app.allowed_for?('pages:create', site_id: 10)).to be(true)
      expect(app.allowed_for?('pages:create', site_id: '20')).to be(true)
      expect(app.allowed_for?('pages:create', site_id: 30)).to be(false)
      expect(app.allowed_for?('pages:create', site_id: nil)).to be(false)
    end

    it 'allows any site for site-scoped permissions when all_sites is true' do
      app = App.new(active: true, all_sites: true, allowed_site_ids: [], permissions: %w[menu_items:update])
      expect(app.allowed_for?('menu_items:update', site_id: 999)).to be(true)
      expect(app.allowed_for?('pages:create', site_id: 999)).to be(false)
    end
  end

  describe '#visible_to_site? and #site_owned?' do
    it 'marks an app created for a single site with only site permissions as site_owned' do
      app = App.new(all_sites: false, allowed_site_ids: [10], created_site_id: 10, permissions: %w[pages:create])
      expect(app.visible_to_site?(10)).to be(true)
      expect(app.site_owned?(10)).to be(true)
      expect(app.visible_to_site?(20)).to be(false)
      expect(app.site_owned?(20)).to be(false)
    end

    it 'never marks global or all_sites apps as owned by a local site' do
      global_all = App.new(all_sites: true, permissions: %w[pages:create])
      expect(global_all.visible_to_site?(10)).to be(true)
      expect(global_all.site_owned?(10)).to be(false)

      global_perm = App.new(all_sites: false, allowed_site_ids: [10], created_site_id: 10, permissions: %w[sites:index pages:create])
      expect(global_perm.visible_to_site?(10)).to be(true)
      expect(global_perm.site_owned?(10)).to be(false)

      shared = App.new(all_sites: false, allowed_site_ids: [10, 20], created_site_id: 10, permissions: %w[pages:create])
      expect(shared.visible_to_site?(10)).to be(true)
      expect(shared.site_owned?(10)).to be(false)
    end
  end
end
