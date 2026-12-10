# frozen_string_literal: true

require 'tmpdir'
require 'fileutils'
require 'action_controller/railtie'
require 'action_view'
require 'active_record'
require 'responders'

RSpec.describe 'Sites::AlbumPhotosController#show format and XHR handling (BUG-20261210-R63W)' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }

  before(:all) do
    @tmpdir = Dir.mktmpdir('weby_album_photos_spec_')
    FileUtils.mkdir_p(File.join(@tmpdir, 'sites/album_photos'))
    FileUtils.mkdir_p(File.join(@tmpdir, 'errors'))
    FileUtils.mkdir_p(File.join(@tmpdir, 'layouts'))

    # Espelha a estrutura real de views: existe apenas show.js.erb (sem show.html.erb nem show.json.erb)
    File.write(
      File.join(@tmpdir, 'sites/album_photos/show.js.erb'),
      "var total = <%= @total_photos %>; var manifest = <%= raw @all_photos_json.to_json %>;"
    )
    File.write(File.join(@tmpdir, 'errors/404.html.erb'), '<h1>404 Not Found</h1>')
    File.write(File.join(@tmpdir, 'errors/500.html.erb'), '<h1>500 Error</h1>')
    File.write(File.join(@tmpdir, 'layouts/weby_pages.html.erb'), '<html><body><%= yield %></body></html>')

    @tracker = {
      album_find_calls: [],
      photos_order_calls: 0,
      redis_pending_calls: 0,
      category_list_calls: 0
    }
    tracker = @tracker

    unless defined?(Weby::ViewsSyncService)
      Object.const_set(:Weby, Module.new) unless defined?(Weby)
      Weby.const_set(:ViewsSyncService, Module.new)
    end
    Weby::ViewsSyncService.define_singleton_method(:pending_counts) do |_key, ids|
      tracker[:redis_pending_calls] += 1
      ids.each_with_object({}) { |id, h| h[id] = 3 }
    end

    fake_image = Struct.new(:prefix) do
      def url(style)
        "https://files.example.test/#{prefix}/#{style}.jpg"
      end
    end

    fake_photo_class = Struct.new(:id, :slug, :description, :view_count, :image, keyword_init: true) do
      def to_param
        id.to_s
      end
    end

    @photo1 = fake_photo_class.new(id: 103_834, slug: 'foto-1', description: 'Foto 1', view_count: 10, image: fake_image.new('p1'))
    @photo2 = fake_photo_class.new(id: 103_835, slug: 'foto-2', description: 'Foto 2', view_count: 5, image: fake_image.new('p2'))
    photos_list = [@photo1, @photo2]

    fake_photos_relation = Object.new
    fake_photos_relation.define_singleton_method(:find_by) do |conditions|
      if conditions.key?(:id)
        photos_list.find { |p| p.id.to_s == conditions[:id].to_s }
      elsif conditions.key?(:slug)
        photos_list.find { |p| p.slug.to_s == conditions[:slug].to_s }
      end
    end
    fake_photos_relation.define_singleton_method(:order) do |*_args|
      tracker[:photos_order_calls] += 1
      photos_list
    end

    @album = Object.new
    @album.define_singleton_method(:slug) { '2025-2-emc-fo' }
    @album.define_singleton_method(:title) { 'Album 2025' }
    @album.define_singleton_method(:publish) { true }
    @album.define_singleton_method(:user) { nil }
    @album.define_singleton_method(:album_photos) { fake_photos_relation }
    @album.define_singleton_method(:category_list) do
      tracker[:category_list_calls] += 1
      ['Eventos', 'Institucional']
    end

    album_ref = @album
    fake_albums_relation = Object.new
    fake_albums_relation.define_singleton_method(:find_by) do |conditions|
      tracker[:album_find_calls] << conditions
      if conditions[:slug] == album_ref.slug || conditions[:id].to_s == '42'
        album_ref
      end
    end

    @site = Object.new
    @site.define_singleton_method(:albums) { fake_albums_relation }

    @app = Class.new(Rails::Application) do
      config.root = '/tmp'
      config.eager_load = false
      config.secret_key_base = 'album_photos_show_format_spec_secret_key_1234567890'
      config.hosts.clear
      config.action_controller.allow_forgery_protection = true
    end
    @app.initialize!
    @app.routes.draw do
      namespace :site, module: 'sites', path: '' do
        resources :albums, path: 'a', only: [:show] do
          resources :album_photos, only: [:show] do
            member do
              get :download
              post :register_view
            end
          end
        end
      end
    end

    unless defined?(::ApplicationController)
      site_ref = @site
      tmpdir_ref = @tmpdir
      routes_helpers = @app.routes.url_helpers
      Object.const_set(:ApplicationController, Class.new(ActionController::Base) do
        include routes_helpers
        prepend_view_path tmpdir_ref
        protect_from_forgery with: :exception, prepend: true
        after_action :count_view

        rescue_from StandardError, with: :render_500
        rescue_from ActionController::UnknownFormat, with: :render_404
        rescue_from ActiveRecord::RecordNotFound, with: :render_404
        rescue_from ActionController::InvalidCrossOriginRequest, with: :render_404

        define_method(:current_site) { site_ref }
        define_method(:current_user) { nil }
        define_method(:choose_layout) { false }
        define_method(:count_view) { nil }

        def render_404(_exception = nil)
          respond_to do |format|
            format.html { render template: 'errors/404', layout: 'weby_pages', status: 404 }
            format.all { head 404 }
          end
        end

        def render_500(exception = nil)
          @last_500_exception = exception
          respond_to do |format|
            format.html { render template: 'errors/500', layout: 'weby_pages', status: 500 }
            format.all { head 500 }
          end
        end
      end)
    end

    Object.const_set(:Sites, Module.new) unless defined?(::Sites)
    load File.expand_path('../../../app/controllers/sites/album_photos_controller.rb', __dir__)
  end

  after(:all) do
    FileUtils.rm_rf(@tmpdir) if @tmpdir && Dir.exist?(@tmpdir)
  end

  before(:each) do
    @tracker[:album_find_calls].clear
    @tracker[:photos_order_calls] = 0
    @tracker[:redis_pending_calls] = 0
    @tracker[:category_list_calls] = 0
  end

  def request_show(path, headers = {})
    env = Rack::MockRequest.env_for("http://ufg.br#{path}", headers)
    status, resp_headers, body = @app.call(env)
    body_str = +''
    body.each { |chunk| body_str << chunk }
    body.close if body.respond_to?(:close)
    [status, resp_headers, body_str]
  end

  describe 'Reproducao: requisicoes nao-XHR/nao-JS devem falhar rapido com 404 sem consultas pesadas nem 500' do
    it 'retorna 404 HTML sem consultar album, fotos nem Redis quando navegador/bot faz GET text/html' do
      status, headers, body = request_show(
        '/a/2025-2-emc-fo/album_photos/103834',
        { 'HTTP_ACCEPT' => 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8' }
      )

      expect(status).to eq(404)
      expect(headers['content-type']).to include('text/html')
      expect(body).to include('404 Not Found')
      expect(@tracker[:album_find_calls]).to be_empty
      expect(@tracker[:photos_order_calls]).to eq(0)
      expect(@tracker[:redis_pending_calls]).to eq(0)
    end

    it 'retorna 404 leve (nunca 500) sem consultas quando bot envia Accept: */* sem XHR' do
      status, _headers, body = request_show(
        '/a/2025-2-emc-fo/album_photos/103834',
        { 'HTTP_ACCEPT' => '*/*' }
      )

      expect(status).to eq(404)
      expect(body).to eq('')
      expect(@tracker[:album_find_calls]).to be_empty
      expect(@tracker[:photos_order_calls]).to eq(0)
      expect(@tracker[:redis_pending_calls]).to eq(0)
    end

    it 'retorna 404 sem consultas quando cliente envia Accept: application/json' do
      status, _headers, _body = request_show(
        '/a/2025-2-emc-fo/album_photos/103834',
        { 'HTTP_ACCEPT' => 'application/json' }
      )

      expect(status).to eq(404)
      expect(@tracker[:album_find_calls]).to be_empty
      expect(@tracker[:photos_order_calls]).to eq(0)
      expect(@tracker[:redis_pending_calls]).to eq(0)
    end

    it 'retorna 404 sem consultas quando cliente omite o header Accept' do
      status, _headers, _body = request_show('/a/2025-2-emc-fo/album_photos/103834', {})

      expect(status).to eq(404)
      expect(@tracker[:album_find_calls]).to be_empty
      expect(@tracker[:photos_order_calls]).to eq(0)
      expect(@tracker[:redis_pending_calls]).to eq(0)
    end

    it 'retorna 404 sem consultas quando XHR pede formato HTML explicito' do
      status, _headers, _body = request_show(
        '/a/2025-2-emc-fo/album_photos/103834',
        {
          'HTTP_X_REQUESTED_WITH' => 'XMLHttpRequest',
          'HTTP_ACCEPT' => 'text/html'
        }
      )

      expect(status).to eq(404)
      expect(@tracker[:album_find_calls]).to be_empty
      expect(@tracker[:photos_order_calls]).to eq(0)
    end
  end

  describe 'Regressao: comportamento XHR JS legitimo, otimizacao de queries e protecao contra crawlers' do
    it 'renderiza show.js.erb com 200 text/javascript para XHR JS e consulta category_list apenas 1 vez' do
      status, headers, body = request_show(
        '/a/2025-2-emc-fo/album_photos/103834',
        {
          'HTTP_X_REQUESTED_WITH' => 'XMLHttpRequest',
          'HTTP_ACCEPT' => '*/*;q=0.5, text/javascript, application/javascript'
        }
      )

      expect(status).to eq(200)
      expect(headers['content-type']).to include('text/javascript')
      expect(body).to include('var total = 2;')
      expect(body).to include('"id":103834')
      expect(body).to include('"id":103835')
      expect(@tracker[:photos_order_calls]).to eq(1)
      expect(@tracker[:redis_pending_calls]).to eq(1)
      expect(@tracker[:category_list_calls]).to eq(1)
    end

    it 'renderiza show.js.erb com 200 text/javascript para XHR com Accept: */*' do
      status, headers, body = request_show(
        '/a/2025-2-emc-fo/album_photos/103834',
        {
          'HTTP_X_REQUESTED_WITH' => 'XMLHttpRequest',
          'HTTP_ACCEPT' => '*/*'
        }
      )

      expect(status).to eq(200)
      expect(headers['content-type']).to include('text/javascript')
      expect(body).to include('"id":103834')
    end

    it 'retorna 404 em XHR para slug inexistente sem tentar find_by(id:) com string nao numerica' do
      status, _headers, _body = request_show(
        '/a/album-inexistente/album_photos/999999',
        {
          'HTTP_X_REQUESTED_WITH' => 'XMLHttpRequest',
          'HTTP_ACCEPT' => 'text/javascript, application/javascript'
        }
      )

      expect(status).to eq(404)
      expect(@tracker[:album_find_calls]).to eq([{ slug: 'album-inexistente' }])
    end

    it 'adiciona rel="nofollow" nos links .photo-card-link e /download de app/views/sites/albums/_photos.html.erb e compila ERB' do
      view_path = File.join(repo_root, 'app/views/sites/albums/_photos.html.erb')
      source = File.read(view_path)

      expect(source).to match(/site_album_album_photo_path.*rel:\s*['"]nofollow['"]/m)
      expect(source).to match(/download_site_album_album_photo_path\(photo\.album\.slug,\s*photo\),\s*\n\s*rel:\s*['"]nofollow['"]/m)

      erubi_src = ActionView::Template::Handlers::ERB::Erubi.new(source).src
      expect { RubyVM::InstructionSequence.compile(erubi_src) }.not_to raise_error
    end
  end
end
