# frozen_string_literal: true

require 'spec_helper'
require 'active_support/all'
require 'action_controller'
require 'action_dispatch/testing/test_request'
require 'action_dispatch/testing/test_response'
require 'action_dispatch/middleware/flash'
require 'active_record'
require 'responders'

RSpec.describe 'BUG-20261214-7HU4: S3 presigned photo downloads, bot guard and non-blocking album #generate' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }
  let(:photo_controller_path) { File.join(repo_root, 'app/controllers/sites/album_photos_controller.rb') }
  let(:albums_controller_path) { File.join(repo_root, 'app/controllers/sites/albums_controller.rb') }
  let(:list_view_path) { File.join(repo_root, 'app/views/sites/albums/_list.html.erb') }
  let(:photo_view_path) { File.join(repo_root, 'app/views/sites/album_photos/_album_photo.html.erb') }

  before(:all) do
    root = File.expand_path('../../..', __dir__)
    require File.join(root, 'lib/weby/bots')

    unless defined?(ApplicationController)
      app_ctrl = Class.new(ActionController::Base) do
        after_action :count_view
        def count_view; end
        def self.choose_layout; nil; end
        def choose_layout; nil; end
        def render_404; head :not_found; end
        def current_user; nil; end
        def sort_direction; 'desc'; end
      end
      Object.const_set(:ApplicationController, app_ctrl)
    end

    unless defined?(CheckSlug)
      Object.const_set(:CheckSlug, Module.new)
    end

    unless defined?(Sites)
      Object.const_set(:Sites, Module.new)
    end

    unless defined?(Weby::AlbumZipService::PRESIGNED_URL_TTL)
      Weby.const_set(:AlbumZipService, Class.new) unless defined?(Weby::AlbumZipService)
      Weby::AlbumZipService.const_set(:PRESIGNED_URL_TTL, 300) unless Weby::AlbumZipService.const_defined?(:PRESIGNED_URL_TTL)
    end

    require File.join(root, 'app/controllers/sites/album_photos_controller')
    require File.join(root, 'app/controllers/sites/albums_controller')
  end

  describe 'reproduction: static source and view guards' do
    it 'removes URI.open and send_data data.read from Sites::AlbumPhotosController' do
      src = File.read(photo_controller_path)
      expect(src).not_to include("require 'open-uri'")
      expect(src).not_to include('URI.open')
      expect(src).not_to include('send_data data.read')
    end

    it 'adds rel="nofollow" to album and photo download links in views' do
      expect(File.read(list_view_path)).to match(/generate_site_album_path.*nofollow/m)
      expect(File.read(photo_view_path)).to match(/download_site_album_album_photo_path.*nofollow/m)
    end
  end

  describe 'Sites::AlbumPhotosController#download' do
    def build_photo_controller(user_agent:, album_photo:, current_site: nil)
      controller = Sites::AlbumPhotosController.new
      req = ActionDispatch::TestRequest.create
      req.env['HTTP_USER_AGENT'] = user_agent
      res = ActionDispatch::TestResponse.new
      res.request = req
      controller.set_request!(req)
      controller.set_response!(res)
      controller.params = ActionController::Parameters.new(album_id: 'album-1', id: '120851')
      controller.define_singleton_method(:current_site) { current_site }
      controller.instance_variable_set(:@album_photo, album_photo) if album_photo
      controller
    end

    it 'rejects bots, crawlers and empty User-Agent with 403 Forbidden before querying album or photo' do
      find_album_called = false
      ['Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)', 'curl/8.5.0', ''].each do |ua|
        controller = build_photo_controller(user_agent: ua, album_photo: nil)
        controller.define_singleton_method(:find_album) { find_album_called = true }
        controller.define_singleton_method(:find_visible_album_photo) { find_album_called = true }

        controller.process(:download)

        expect(controller.response.status).to eq(403)
        expect(find_album_called).to be(false)
      end
    end

    it 'redirects human S3 photo downloads to a presigned S3 URL with attachment Content-Disposition without loading bytes into RAM' do
      presigned_calls = []
      fake_s3_object = Object.new
      fake_s3_object.define_singleton_method(:presigned_url) do |http_method, **kwargs|
        presigned_calls << [http_method, kwargs]
        'https://ceph.example.test/bucket/up/1/albums/10/o/foto_120851.jpg?X-Amz-Signature=abc'
      end

      fake_image = Object.new
      fake_image.define_singleton_method(:options) { { storage: :s3 } }
      fake_image.define_singleton_method(:original_filename) { 'foto 120851.jpg' }
      fake_image.define_singleton_method(:content_type) { 'image/jpeg' }
      fake_image.define_singleton_method(:s3_object) { |style| style == :o ? fake_s3_object : raise("unexpected #{style}") }
      fake_image.define_singleton_method(:url) { |_style| raise('must not fetch image.url into RAM') }

      fake_photo = Struct.new(:id, :image).new(120_851, fake_image)
      controller = build_photo_controller(
        user_agent: 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36',
        album_photo: fake_photo
      )
      controller.define_singleton_method(:find_album) {}
      controller.define_singleton_method(:find_visible_album_photo) {}

      controller.process(:download)

      expect(controller.response.status).to eq(302)
      expect(controller.response.location).to start_with('https://ceph.example.test/bucket/up/1/albums/10/o/foto_120851.jpg')
      expect(presigned_calls.size).to eq(1)
      expect(presigned_calls.first[0]).to eq(:get)
      expect(presigned_calls.first[1][:expires_in]).to eq(300)
      expect(presigned_calls.first[1][:response_content_disposition]).to include('attachment')
      expect(presigned_calls.first[1][:response_content_disposition]).to include('foto 120851.jpg')
    end

    it 'preserves send_file for local storage and raises RecordNotFound when local file is missing' do
      sent_files = []
      existing_file = File.join(repo_root, 'Gemfile')

      local_image = Object.new
      local_image.define_singleton_method(:options) { { storage: :filesystem } }
      local_image.define_singleton_method(:original_filename) { 'local.jpg' }
      local_image.define_singleton_method(:content_type) { 'image/jpeg' }
      local_image.define_singleton_method(:path) { |_style| existing_file }

      controller = build_photo_controller(
        user_agent: 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36',
        album_photo: Struct.new(:id, :image).new(1, local_image)
      )
      controller.define_singleton_method(:find_album) {}
      controller.define_singleton_method(:find_visible_album_photo) {}
      controller.define_singleton_method(:send_file) { |path, opts = {}| sent_files << [path, opts]; head :ok }

      controller.process(:download)
      expect(sent_files.size).to eq(1)
      expect(sent_files.first[0]).to eq(existing_file)

      missing_image = Object.new
      missing_image.define_singleton_method(:options) { { storage: :filesystem } }
      missing_image.define_singleton_method(:original_filename) { 'missing.jpg' }
      missing_image.define_singleton_method(:content_type) { 'image/jpeg' }
      missing_image.define_singleton_method(:path) { |_style| '/tmp/nonexistent-weby-photo-xyz.jpg' }

      controller_missing = build_photo_controller(
        user_agent: 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36',
        album_photo: Struct.new(:id, :image).new(2, missing_image)
      )
      controller_missing.define_singleton_method(:find_album) {}
      controller_missing.define_singleton_method(:find_visible_album_photo) {}

      expect { controller_missing.process(:download) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe 'Sites::AlbumsController#generate' do
    def build_albums_controller(service:, album:, xhr: false, format: 'html', method: 'GET')
      controller = Sites::AlbumsController.new
      req = ActionDispatch::TestRequest.create
      req.extend(ActionDispatch::Flash::RequestMethods)
      req.env['REQUEST_METHOD'] = method
      req.env['HTTP_USER_AGENT'] = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36'
      req.env['HTTP_X_REQUESTED_WITH'] = 'XMLHttpRequest' if xhr
      req.env['HTTP_ACCEPT'] = format == 'json' ? 'application/json' : 'text/html'
      res = ActionDispatch::TestResponse.new
      res.request = req
      controller.set_request!(req)
      controller.set_response!(res)
      controller.params = ActionController::Parameters.new(id: album.slug, format: format)
      controller.instance_variable_set(:@album, album)
      controller.define_singleton_method(:check_current_site) {}
      controller.define_singleton_method(:load_extension) {}
      controller.define_singleton_method(:find_album) {}
      controller.define_singleton_method(:ensure_album_visible!) {}
      controller.define_singleton_method(:album_zip_service) { service }
      controller.define_singleton_method(:site_album_path) { |slug| "/a/#{slug}" }
      controller
    end

    it 'never runs synchronous stream_generated_zip when S3 is configured and cache is cold; enqueues async job and returns 202 (JSON) or redirect (HTML) with Retry-After' do
      enqueued = 0
      streamed = false
      service = Object.new
      service.define_singleton_method(:cached_ready?) { false }
      service.define_singleton_method(:s3_configured?) { true }
      service.define_singleton_method(:enqueue_if_needed!) do
        enqueued += 1
        { status: 'processing', enqueued: true }
      end

      photos_rel = Object.new
      photos_rel.define_singleton_method(:none?) { false }
      album = Struct.new(:id, :slug, :album_photos).new(10, 'album-grande', photos_rel)

      c_get_html = build_albums_controller(service: service, album: album, xhr: false, format: 'html', method: 'GET')
      c_get_html.define_singleton_method(:stream_generated_zip) { |_s| streamed = true }
      c_get_html.process(:generate)
      expect(streamed).to be(false)
      expect(enqueued).to eq(0)
      expect(c_get_html.response.status).to eq(302)

      c_json = build_albums_controller(service: service, album: album, xhr: true, format: 'json', method: 'POST')
      c_json.define_singleton_method(:stream_generated_zip) { |_s| streamed = true }
      c_json.process(:generate)

      expect(streamed).to be(false)
      expect(enqueued).to eq(1)
      expect(c_json.response.status).to eq(202)
      expect(c_json.response.headers['Retry-After']).to eq('5')
      expect(JSON.parse(c_json.response.body)).to eq('status' => 'processing')

      c_html = build_albums_controller(service: service, album: album, xhr: false, format: 'html', method: 'POST')
      c_html.define_singleton_method(:stream_generated_zip) { |_s| streamed = true }
      c_html.process(:generate)

      expect(streamed).to be(false)
      expect(enqueued).to eq(2)
      expect(c_html.response.status).to eq(302)
      expect(c_html.response.headers['Retry-After']).to eq('5')
      expect(c_html.response.location).to end_with('/a/album-grande')
    end

    it 'returns 422 when album has no photos in S3 mode and preserves local stream_generated_zip when S3 is not configured' do
      empty_rel = Object.new
      empty_rel.define_singleton_method(:none?) { true }
      empty_album = Struct.new(:id, :slug, :album_photos).new(11, 'album-vazio', empty_rel)

      s3_service = Object.new
      s3_service.define_singleton_method(:cached_ready?) { false }
      s3_service.define_singleton_method(:s3_configured?) { true }

      c_empty = build_albums_controller(service: s3_service, album: empty_album, method: 'POST')
      c_empty.process(:generate)
      expect(c_empty.response.status).to eq(422)

      local_streamed = false
      local_service = Object.new
      local_service.define_singleton_method(:cached_ready?) { false }
      local_service.define_singleton_method(:s3_configured?) { false }

      c_local = build_albums_controller(service: local_service, album: empty_album)
      c_local.define_singleton_method(:stream_generated_zip) { |_s| local_streamed = true; head :ok }
      c_local.process(:generate)
      expect(local_streamed).to be(true)
    end
  end
end
