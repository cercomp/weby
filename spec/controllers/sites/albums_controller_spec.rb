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
  end
end
