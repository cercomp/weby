require 'rails_helper'

RSpec.describe 'Sites AlbumPhotos', type: :request do
  let!(:locale) { Locale.first || create(:locale, name: 'pt-BR') }
  let!(:site) { create(:site, name: 'photos-site', locales: [locale]) }
  let!(:user) { create(:user) }
  let(:test_image) { fixture_file_upload(Rails.root.join('app/assets/images/mime_list/photoshop.png'), 'image/png') }

  let!(:album) do
    alb = Album.new(
      site: site,
      user: user,
      publish: true,
      slug: 'meu-album',
      skip_photos_limit_validation: true,
      i18ns_attributes: [{ locale_id: locale.id, title: 'Meu Album' }]
    )
    alb.save(validate: false)
    alb.album_photos.create!(image: test_image, user: user, is_cover: true, position: 1)
    alb
  end

  let!(:photo) { album.album_photos.first }

  describe 'GET /a/:album_id/album_photos/:id (JS)' do
    it 'renders album photo popup as JS successfully with Unsplash viewer markup and manifest' do
      host! 'photos-site.lvh.me'
      get "/a/#{album.slug}/album_photos/#{photo.id}", xhr: true
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq('text/javascript')
      expect(response.body).to include('photo-viewer-overlay')
      expect(response.body).to include('unsplash-viewer')
      expect(response.body).to include('photo-viewer-content')
      expect(response.body).to include('photo-stage')
      expect(response.body).to include('photo-stage-frame')
      expect(response.body).to include('viewer-outside-close')
      expect(response.body).to include('album-photos-manifest')
      expect(response.body).to include('WEBY.initAlbumPhoto')
    end

    it 'returns 404 when album does not exist' do
      host! 'photos-site.lvh.me'
      get '/a/non-existent-album/album_photos/999999', xhr: true
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'GET /a/:album_id (HTML & JSON)' do
    it 'renders album show page with Unsplash editorial hero, masonry grid, and manifest' do
      host! 'photos-site.lvh.me'
      get "/a/#{album.slug}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('id="album-all-photos-data"')
      expect(response.body).to include('album-editorial-hero')
      expect(response.body).to include('background-image: url(')
      expect(response.body).to include('cover-content')
      expect(response.body).to include('modern-photos-grid')
      expect(response.body).to include('unsplash-masonry')
      expect(response.body).to include('photo-card-download-btn')
      expect(response.body).to include("/a/#{album.slug}/album_photos/#{photo.id}/register_view")
    end

    it 'renders menu_i18n translator without inline jQuery ($) calls before base.js loads' do
      skin = site.skins.create!(theme: 'level3', name: 'L3', active: true)
      comp = MenuI18nComponent.new(skin: skin, place_holder: 'top', publish: true)
      comp.use_translator = '1'
      comp.save!

      host! 'photos-site.lvh.me'
      get "/a/#{album.slug}"
      expect(response).to have_http_status(:ok)
      before_base = response.body.split('/assets/base').first
      expect(before_base).not_to include('$(')
      expect(before_base).to include('translateOnInit')
    end

    it 'renders album json format with all photos manifest' do
      host! 'photos-site.lvh.me'
      get "/a/#{album.slug}.json"
      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json['album_title']).to eq('Meu Album')
      expect(json['total_photos']).to eq(1)
      expect(json['photos']).to be_an(Array)
      expect(json['photos'].first['id']).to eq(photo.id)
    end
  end

  describe 'POST /a/:album_id/album_photos/:id/register_view' do
    it 'increments photo views in Redis buffer and reflects updated count immediately on album show' do
      host! 'photos-site.lvh.me'
      Weby.redis&.hdel('weby:views:album_photos', photo.id.to_s)
      initial_views = photo.view_count.to_i

      post "/a/#{album.slug}/album_photos/#{photo.id}/register_view",
           headers: { 'User-Agent' => 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36' }

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['views']).to eq(initial_views + 1)

      get "/a/#{album.slug}"
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("\"views\":#{initial_views + 1}")
    ensure
      Weby.redis&.hdel('weby:views:album_photos', photo.id.to_s)
    end

    it 'increments photo views in DB when Redis is unavailable' do
      allow(Weby).to receive(:redis).and_return(nil)
      host! 'photos-site.lvh.me'

      expect {
        post "/a/#{album.slug}/album_photos/#{photo.id}/register_view",
             headers: { 'User-Agent' => 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36' }
      }.to change { photo.reload.view_count.to_i }.by(1)

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)['views']).to eq(photo.view_count)
    end

    it 'returns 403 Forbidden for bot user-agents without incrementing' do
      allow(Weby).to receive(:redis).and_return(nil)
      host! 'photos-site.lvh.me'

      expect {
        post "/a/#{album.slug}/album_photos/#{photo.id}/register_view",
             headers: { 'User-Agent' => 'Googlebot/2.1' }
      }.not_to change { photo.reload.view_count.to_i }

      expect(response).to have_http_status(:forbidden)
    end
  end
end
