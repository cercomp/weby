require 'spec_helper'
require 'yaml'
require 'uri'
require 'sassc'
require 'terser'
require 'active_model'
require 'active_support/core_ext/object/blank'
require 'active_support/core_ext/string/inflections'
require 'active_support/core_ext/numeric/time'
require 'active_support/core_ext/time/calculations'
require 'action_controller'
require 'action_dispatch'

require_relative '../../../lib/weby/extensions/shortener'
require_relative '../../../lib/weby/extensions/gallery'

RSpec.describe 'Weby Optional URL Shortener Extension' do
  describe 'Extension registration, routes, permissions and menu' do
    it 'defines Shortener and Gallery core extension metadata cleanly' do
      expect(Shortener::VERSION).to eq('1.0.0')
      expect(Shortener::POSITION).to eq(:last)
      expect(Shortener::SETTINGS).to include(:from_core, :allow_external_urls)
      expect(Gallery::SETTINGS).to include(:from_core, :photos_limit, :show_author)
    end

    it 'wires core extension settings dynamically in config/initializers/weby.rb' do
      init_src = File.read(File.expand_path('../../../config/initializers/weby.rb', __dir__))
      expect(init_src).to include('ext_mod.const_defined?(:SETTINGS)')
    end

    it 'declares /r/:code public redirect and /admin/shortener + /admin/short_urls routes' do
      routes_src = File.read(File.expand_path('../../../config/routes.rb', __dir__))
      expect(routes_src).to include("get 'r/:code', to: 'short_urls#redirect', as: :short_url_redirect")
      expect(routes_src).to include("get 'shortener', to: 'short_urls#index'")
      expect(routes_src).to include('resources :short_urls, except: [:show]')
      expect(routes_src).to include('post :quick_create')
    end

    it 'registers short_urls permissions in lib/weby/config/rights.yml' do
      rights = YAML.load_file(File.expand_path('../../../lib/weby/config/rights.yml', __dir__))
      short_urls_rights = rights.dig('rights', 'short_urls')
      expect(short_urls_rights).to be_a(Hash)
      expect(short_urls_rights.dig('index', 'action')).to include('index')
      expect(short_urls_rights.dig('new', 'action')).to include('quick_create')
      expect(short_urls_rights.dig('edit', 'action')).to include('toggle')
      expect(short_urls_rights.dig('destroy', 'action')).to include('destroy_many')
    end

    it 'adds icon and active path matcher for shortener in AdminMenuHelper' do
      helper_src = File.read(File.expand_path('../../../app/helpers/admin_menu_helper.rb', __dir__))
      expect(helper_src).to include("when 'shortener'")
      expect(helper_src).to include("shortener: 'link fw'")
    end
  end

  describe 'ShortUrl URL normalization, validation and safety rules' do
    let(:model_class) do
      # Load ShortUrl with a minimal ActiveModel-backed ApplicationRecord stub (no DB required)
      unless defined?(ApplicationRecord)
        stub_base = Class.new do
          include ActiveModel::Model
          include ActiveModel::Validations
          include ActiveModel::Validations::Callbacks

          class << self
            def belongs_to(*); end
            def scope(*); end
            def validates(*args)
              options = args.last.is_a?(Hash) ? args.pop.dup : {}
              options.delete(:uniqueness)
              super(*args, **options) unless options.empty?
            end
          end

          attr_accessor :id, :site, :site_id, :user, :code, :target_url, :title,
                        :clicks_count, :active, :expires_at

          def active?
            !!@active
          end
        end
        Object.const_set(:ApplicationRecord, stub_base)
      end

      require_relative '../../../app/models/short_url'
      ShortUrl
    end

    let(:site_without_external) do
      ext = Struct.new(:name, :allow_external_urls).new('shortener', false)
      Struct.new(:id, :domain, :extensions).new(1, 'ufg.br', [ext])
    end

    let(:site_with_external) do
      ext = Struct.new(:name, :allow_external_urls).new('shortener', true)
      Struct.new(:id, :domain, :extensions).new(2, 'ufg.br', [ext])
    end

    before do
      allow(Time).to receive(:current).and_return(Time.utc(2026, 12, 14, 17, 0, 0))
    end

    it 'normalizes same-host URLs to clean internal paths' do
      expect(
        model_class.normalize_target_url_value('https://cercomp.ufg.br/e/42-evento?utm=1#top', request_host: 'cercomp.ufg.br')
      ).to eq('/e/42-evento?utm=1#top')

      expect(
        model_class.normalize_target_url_value('https://externo.org/docs', request_host: 'cercomp.ufg.br')
      ).to eq('https://externo.org/docs')
    end

    it 'accepts internal portal paths and institutional domain URLs' do
      record = model_class.new(site: site_without_external, code: 'edital2026', target_url: '/n/123-edital', active: true)
      expect(record).to be_valid
      expect(record.short_path).to eq('/r/edital2026')
      expect(record.full_short_url('https://ufg.br/')).to eq('https://ufg.br/r/edital2026')

      same_domain = model_class.new(site: site_without_external, code: 'pos2026', target_url: 'https://prpg.ufg.br/p/editais', active: true)
      expect(same_domain).to be_valid
    end

    it 'rejects dangerous schemes, protocol-relative URLs, CRLF, reserved codes and redirect loops' do
      [
        { code: 'ok12', target_url: 'javascript:alert(1)' },
        { code: 'ok12', target_url: 'data:text/html,<h1>x</h1>' },
        { code: 'ok12', target_url: '//evil.example/phish' },
        { code: 'ok12', target_url: "/e/1\r\nSet-Cookie: a=b" },
        { code: 'admin', target_url: '/p/sobre' },
        { code: 'meu-loop', target_url: '/r/meu-loop' }
      ].each do |attrs|
        rec = model_class.new(site: site_with_external, active: true, **attrs)
        expect(rec).not_to be_valid, "Expected invalid for #{attrs.inspect}"
      end
    end

    it 'blocks external domains by default and allows them only when allow_external_urls is enabled' do
      blocked = model_class.new(site: site_without_external, code: 'ext1', target_url: 'https://example.org/forms', active: true)
      expect(blocked).not_to be_valid
      expect(blocked.errors[:target_url]).not_to be_empty

      allowed = model_class.new(site: site_with_external, code: 'ext2', target_url: 'https://example.org/forms', active: true)
      expect(allowed).to be_valid
      expect(allowed.external_target?).to be(true)
    end

    it 'evaluates available? and expired? accurately' do
      active_rec = model_class.new(active: true, expires_at: Time.utc(2026, 12, 20, 0, 0, 0))
      expired_rec = model_class.new(active: true, expires_at: Time.utc(2026, 12, 10, 0, 0, 0))
      inactive_rec = model_class.new(active: false, expires_at: nil)

      expect(active_rec.available?).to be(true)
      expect(active_rec.expired?).to be(false)
      expect(expired_rec.available?).to be(false)
      expect(expired_rec.expired?).to be(true)
      expect(inactive_rec.available?).to be(false)
    end
  end

  describe 'Sites::ShortUrlsController redirect behavior' do
    let(:controller_source) do
      File.read(File.expand_path('../../../app/controllers/sites/short_urls_controller.rb', __dir__))
    end
    let(:admin_controller_source) do
      File.read(File.expand_path('../../../app/controllers/sites/admin/short_urls_controller.rb', __dir__))
    end

    it 'checks shortener extension, skips bot click inflation, sets no-store and redirects with 302' do
      expect(controller_source).to include("current_site.has_extension('shortener')")
      expect(controller_source).to include('ShortUrl.find_active_by_code(current_site, params[:code])')
      expect(controller_source).to include('short_url.register_click!')
      expect(controller_source).to include("response.headers['Cache-Control'] = 'no-store'")
      expect(controller_source).to include('redirect_to short_url.target_url, status: :found, allow_other_host: short_url.external_target?')
    end

    it 'protects admin controller with require_user, check_authorization, ensure_shortener_extension and SortSanitizer' do
      expect(admin_controller_source).to include('before_action :require_user')
      expect(admin_controller_source).to include('before_action :check_authorization')
      expect(admin_controller_source).to include('before_action :ensure_shortener_extension')
      expect(admin_controller_source).to include('Weby::SortSanitizer.sanitize')
      expect(admin_controller_source).to include('def quick_create')
    end
  end

  describe 'Assets compilation and share integration' do
    it 'compiles app/assets/stylesheets/short_urls.scss cleanly with SassC' do
      scss = File.read(File.expand_path('../../../app/assets/stylesheets/short_urls.scss', __dir__))
      css = SassC::Engine.new(scss, syntax: :scss).render
      expect(css).to include('.weby-short-url-btn')
      expect(css).to include('.is-copied')
    end

    it 'minifies app/assets/javascripts/short_urls.js cleanly with Terser' do
      js = File.read(File.expand_path('../../../app/assets/javascripts/short_urls.js', __dir__))
      minified = Terser.compile(js)
      expect(minified).to include('copyShortUrl')
      expect(minified).to include('quickShortenEndpoint')
    end

    it 'integrates short URL sharing into SitesHelper#render_social_share' do
      helper_src = File.read(File.expand_path('../../../app/helpers/sites_helper.rb', __dir__))
      expect(helper_src).to include('def short_url_for_current_request')
      expect(helper_src).to include('def render_short_url_share_button')
      expect(helper_src).to include('render_short_url_share_button(obj)')
    end
  end
end
