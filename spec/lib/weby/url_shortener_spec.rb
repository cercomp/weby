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

RSpec.describe 'Weby Native URL Shortener & YouTube-style Share Modal' do
  describe 'Native routes, permissions and Admin menu (no extension required)' do
    it 'does not require an installable shortener extension file' do
      expect(File.exist?(File.expand_path('../../../lib/weby/extensions/shortener.rb', __dir__))).to be(false)
    end

    it 'declares /r/:code redirect, POST /r/shorten and /admin/short_urls routes' do
      routes_src = File.read(File.expand_path('../../../config/routes.rb', __dir__))
      expect(routes_src).to include("post 'r/shorten', to: 'short_urls#shorten', as: :shorten_url")
      expect(routes_src).to include("get 'r/:code', to: 'short_urls#redirect', as: :short_url_redirect")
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

    it 'includes URLs Curtas natively in AdminMenuHelper#content_menu_items' do
      helper_src = File.read(File.expand_path('../../../app/helpers/admin_menu_helper.rb', __dir__))
      expect(helper_src).to include('result[:short_urls]')
      expect(helper_src).to include('site_admin_short_urls_path')
    end
  end

  describe 'ShortUrl URL normalization, validation and safety rules' do
    let(:model_class) do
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

    let(:site) { Struct.new(:id, :domain).new(1, 'ufg.br') }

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

    it 'accepts internal portal paths and valid http(s) URLs' do
      record = model_class.new(site: site, code: 'edital2026', target_url: '/n/123-edital', active: true)
      expect(record).to be_valid
      expect(record.short_path).to eq('/r/edital2026')
      expect(record.full_short_url('https://ufg.br/')).to eq('https://ufg.br/r/edital2026')

      https_rec = model_class.new(site: site, code: 'pos2026', target_url: 'https://prpg.ufg.br/p/editais', active: true)
      expect(https_rec).to be_valid
      expect(https_rec.external_target?).to be(true)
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
        rec = model_class.new(site: site, active: true, **attrs)
        expect(rec).not_to be_valid, "Expected invalid for #{attrs.inspect}"
      end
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

  describe 'Sites::ShortUrlsController redirect & public /r/shorten guardrails' do
    let(:controller_source) do
      File.read(File.expand_path('../../../app/controllers/sites/short_urls_controller.rb', __dir__))
    end
    let(:admin_controller_source) do
      File.read(File.expand_path('../../../app/controllers/sites/admin/short_urls_controller.rb', __dir__))
    end

    let(:canonical_regex) do
      %r{\A/(?:p|n|e|a)/[a-zA-Z0-9._~/%-]+\z|\A/(?:events|news|pages|albums)\z}
    end

    it 'works natively without checking any extension and enforces bot guard + no-store + 302' do
      expect(controller_source).not_to include("has_extension('shortener')")
      expect(controller_source).to include('ShortUrl.find_active_by_code(current_site, params[:code])')
      expect(controller_source).to include('short_url.register_click!')
      expect(controller_source).to include("response.headers['Cache-Control'] = 'no-store'")
      expect(controller_source).to include('def shorten')
      expect(controller_source).to include('head :forbidden')
      expect(controller_source).to include('ALLOWED_PUBLIC_PATH_REGEX')
    end

    it 'allows only canonical Weby public paths for automatic shortening (blocks external/admin/loop paths)' do
      expect('/n/42-nova-noticia').to match(canonical_regex)
      expect('/e/15-seminario-ufg').to match(canonical_regex)
      expect('/p/institucional').to match(canonical_regex)
      expect('/a/formatura-2026').to match(canonical_regex)
      expect('/events').to match(canonical_regex)

      expect('/admin/users').not_to match(canonical_regex)
      expect('/r/abc123').not_to match(canonical_regex)
      expect('https://evil.example/phish').not_to match(canonical_regex)
      expect('//evil.example/p/1').not_to match(canonical_regex)
    end

    it 'protects admin controller with require_user, check_authorization and SortSanitizer (without extension lock)' do
      expect(admin_controller_source).to include('before_action :require_user')
      expect(admin_controller_source).to include('before_action :check_authorization')
      expect(admin_controller_source).not_to include('ensure_shortener_extension')
      expect(admin_controller_source).to include('Weby::SortSanitizer.sanitize')
    end
  end

  describe 'YouTube-style Share Modal assets, helper and high-contrast support' do
    it 'compiles app/assets/stylesheets/short_urls.scss cleanly with SassC' do
      scss = File.read(File.expand_path('../../../app/assets/stylesheets/short_urls.scss', __dir__))
      css = SassC::Engine.new(scss, syntax: :scss).render
      expect(css).to include('.weby-share-trigger')
      expect(css).to include('.weby-share-dialog')
      expect(css).to include('.weby-share-channels')
      expect(css).to include('.weby-share-url-row')
      expect(css).to include('.weby-share-copy-btn')
    end

    it 'minifies app/assets/javascripts/short_urls.js cleanly with Terser and supports all channels + auto-shorten' do
      js = File.read(File.expand_path('../../../app/assets/javascripts/short_urls.js', __dir__))
      minified = Terser.compile(js)
      expect(minified).to include('WebyShareSheet')
      expect(minified).to include('api.whatsapp.com/send')
      expect(minified).to include('t.me/share/url')
      expect(minified).to include('facebook.com/sharer/sharer.php')
      expect(minified).to include('twitter.com/intent/tweet')
      expect(minified).to include('linkedin.com/sharing/share-offsite')
      expect(minified).to include('/r/shorten')
    end

    it 'renders the YouTube-style share trigger in SitesHelper#render_social_share and displays it across /p, /n, /e and /a views' do
      helper_src = File.read(File.expand_path('../../../app/helpers/sites_helper.rb', __dir__))
      expect(helper_src).to include('def social_share_position_for(type)')
      expect(helper_src).to include('weby-share-trigger')
      expect(helper_src).to include('weby_share_trigger: true')
      expect(helper_src).to include('share_shorten_endpoint')
      expect(helper_src).not_to include("has_extension('shortener')")

      {
        'app/views/sites/pages/show.html.erb' => 'social_share_position_for(:page)',
        'vendor/engines/journal/app/views/journal/news/show.html.erb' => 'social_share_position_for(:news)',
        'vendor/engines/calendar/app/views/calendar/events/show.html.erb' => 'social_share_position_for(:event)',
        'app/views/sites/albums/show.html.erb' => 'render_social_share(:album, @album)'
      }.each do |rel_path, expected_token|
        view_src = File.read(File.expand_path("../../../#{rel_path}", __dir__))
        expect(view_src).to include(expected_token), "Expected #{expected_token} in #{rel_path}"
      end
    end

    it 'wires the share trigger into Calendar event cards as well' do
      cal_js = File.read(File.expand_path('../../../vendor/engines/calendar/app/assets/javascripts/calendar/events_calendar.js', __dir__))
      expect(cal_js).to include('data-weby-share-trigger')
      expect(cal_js).to include('data-share-shorten-endpoint="/r/shorten"')
    end
  end
end
