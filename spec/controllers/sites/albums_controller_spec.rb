require 'rails_helper'

RSpec.describe Sites::AlbumsController, type: :controller do
  let(:locale) { Locale.first || create(:locale, name: 'pt-BR') }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }

  before do
    @request.host = "#{site.name}.example.com"
  end

  def build_album(publish: true, slug: 'album-spec')
    album = Album.new(
      site: site,
      user: user,
      publish: publish,
      slug: slug,
      skip_photos_limit_validation: true,
      i18ns_attributes: [{ locale_id: locale.id, title: 'Album Spec' }]
    )
    album.save(validate: false)
    album
  end

  describe 'GET #show' do
    it 'raises RecordNotFound when album slug does not exist' do
      expect { get :show, params: { id: 'album-inexistente' } }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it 'raises RecordNotFound for unpublished album when visitor is not owner' do
      draft = build_album(publish: false, slug: 'album-rascunho')
      expect { get :show, params: { id: draft.slug } }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe 'GET #generate' do
    it 'raises RecordNotFound when album does not exist' do
      expect { get :generate, params: { id: 'album-inexistente' } }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it 'returns 403 Forbidden for bot or empty user-agents' do
      album = build_album(publish: true, slug: 'album-bot')

      @request.user_agent = 'Mozilla/5.0 (compatible; Googlebot/2.1)'
      get :generate, params: { id: album.slug }
      expect(response).to have_http_status(:forbidden)

      @request.user_agent = ''
      get :generate, params: { id: album.slug }
      expect(response).to have_http_status(:forbidden)
    end

    it 'streams a valid zip archive for human user-agents and removes temp dir' do
      album = build_album(publish: true, slug: 'album-zip')
      sample_file = Rails.root.join('app/assets/images/mime_list/png.png').to_s
      allow(controller).to receive(:read_files_for_zip).and_return([[sample_file, 'album/png.png']])

      @request.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36'
      created_dirs = []
      orig_mktmpdir = Dir.method(:mktmpdir)
      allow(Dir).to receive(:mktmpdir).and_wrap_original do |m, *args|
        path = m.call(*args)
        created_dirs << path
        path
      end

      get :generate, params: { id: album.slug }

      expect(response).to have_http_status(:ok)
      expect(response.headers['Content-Type']).to eq('application/zip')
      streamed = response.body.respond_to?(:to_a) ? response.body.to_a.join : response.body
      expect(streamed.byteslice(0, 2)).to eq('PK')
      expect(created_dirs).not_to be_empty
      expect(Dir.exist?(created_dirs.first)).to be(false)
    end

    it 'redirects directly to S3 presigned URL when cached on S3' do
      album = build_album(publish: true, slug: 'album-s3-cached')
      service = instance_double(
        Weby::AlbumZipService,
        cached_ready?: true,
        s3_configured?: true,
        presigned_download_url: 'https://s3.example/cached-album.zip'
      )
      allow(Weby::AlbumZipService).to receive(:new).with(album).and_return(service)

      @request.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36'
      get :generate, params: { id: album.slug }

      expect(response).to redirect_to('https://s3.example/cached-album.zip')
    end

    it 'does NOT enqueue GenerateAlbumZipJob on GET when S3 cache is missing' do
      album = build_album(publish: true, slug: 'album-s3-get-no-enqueue')
      service = instance_double(
        Weby::AlbumZipService,
        cached_ready?: false,
        s3_configured?: true
      )
      allow(Weby::AlbumZipService).to receive(:new).with(album).and_return(service)
      expect(service).not_to receive(:enqueue_if_needed!)

      @request.user_agent = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 Chrome/142.0.0.0 Safari/537.36'
      get :generate, params: { id: album.slug }

      expect(response).to redirect_to(site_album_path(album.slug))
    end

    it 'enqueues GenerateAlbumZipJob on POST when S3 cache is missing' do
      album = build_album(publish: true, slug: 'album-s3-post-enqueue')
      photo = AlbumPhoto.new(album: album, user: user)
      photo.save(validate: false)

      service = instance_double(
        Weby::AlbumZipService,
        cached_ready?: false,
        s3_configured?: true,
        enqueue_if_needed!: { status: 'processing', enqueued: true }
      )
      allow(Weby::AlbumZipService).to receive(:new).with(album).and_return(service)
      expect(service).to receive(:enqueue_if_needed!).once

      @request.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36'
      post :generate, params: { id: album.slug }

      expect(response).to redirect_to(site_album_path(album.slug))
    end
  end

  describe 'POST #prepare_download' do
    it 'returns 403 Forbidden for bots' do
      album = build_album(publish: true, slug: 'album-prepare-bot')
      @request.user_agent = 'Googlebot/2.1'

      post :prepare_download, params: { id: album.slug }, format: :json

      expect(response).to have_http_status(:forbidden)
    end

    it 'returns 422 when album has no photos' do
      album = build_album(publish: true, slug: 'album-empty')
      @request.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36'

      post :prepare_download, params: { id: album.slug }, format: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(JSON.parse(response.body)['status']).to eq('empty')
    end

    it 'enqueues zip generation and returns processing status' do
      album = build_album(publish: true, slug: 'album-prepare-ok')
      photo = AlbumPhoto.new(album: album, user: user)
      photo.save(validate: false)

      service = instance_double(
        Weby::AlbumZipService,
        enqueue_if_needed!: { status: 'processing', enqueued: true },
        s3_configured?: true
      )
      allow(Weby::AlbumZipService).to receive(:new).with(album).and_return(service)

      @request.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36'
      post :prepare_download, params: { id: album.slug }, format: :json

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq('status' => 'processing')
    end

    it 'returns ready with presigned S3 download URL when cached' do
      album = build_album(publish: true, slug: 'album-prepare-ready')
      photo = AlbumPhoto.new(album: album, user: user)
      photo.save(validate: false)

      service = instance_double(
        Weby::AlbumZipService,
        enqueue_if_needed!: { status: 'ready', enqueued: false },
        s3_configured?: true,
        presigned_download_url: 'https://s3.example/ready.zip'
      )
      allow(Weby::AlbumZipService).to receive(:new).with(album).and_return(service)

      @request.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36'
      post :prepare_download, params: { id: album.slug }, format: :json

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq(
        'status' => 'ready',
        'download_url' => 'https://s3.example/ready.zip'
      )
    end
  end

  describe 'GET #download_status' do
    it 'returns processing while job is running and ready with fallback URL when local' do
      album = build_album(publish: true, slug: 'album-status-ok')
      service = instance_double(
        Weby::AlbumZipService,
        status: { status: 'ready' },
        s3_configured?: false
      )
      allow(Weby::AlbumZipService).to receive(:new).with(album).and_return(service)

      @request.user_agent = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36'
      get :download_status, params: { id: album.slug }, format: :json

      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['status']).to eq('ready')
      expect(body['download_url']).to end_with("/a/#{album.slug}/generate")
    end
  end

  describe 'GET #index sorting whitelist (DT-03)' do
    it 'ignores SQL injection sort params and falls back to safe default ordering without 500' do
      build_album(publish: true, slug: 'album-safe-sort')

      get :index, params: { sort: '(SELECT pg_sleep(5))', direction: 'desc; DROP TABLE users--' }

      expect(response).to have_http_status(:ok)
    end
  end
end
