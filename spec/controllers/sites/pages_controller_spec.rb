require "rails_helper"

describe Sites::PagesController do
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }

  before do
    @request.host = "#{site.name}.example.com"
  end

  describe "GET #index" do
    it "assigns published @pages and supports JSON format" do
      published_page = create(:page, site: site, user: user, publish: true)
      draft_page = create(:page, site: site, user: user, publish: false)

      get :index
      expect(response).to have_http_status(:ok)
      expect(assigns(:pages)).to include(published_page)
      expect(assigns(:pages)).not_to include(draft_page)

      get :index, format: :json
      expect(response).to have_http_status(:ok)
      parsed = JSON.parse(response.body)
      expect(parsed['meta']['total']).to eq(1)
    end
  end

  describe "GET #show" do
    it "shows published page on canonical slug path" do
      page = create(:page, site: site, user: user, publish: true)
      get :show, params: { id: page.to_param }
      expect(response).to have_http_status(:ok)
    end

    it "redirects numeric id to canonical slug path with 301" do
      page = create(:page, site: site, user: user, publish: true)
      get :show, params: { id: page.id }
      expect(response).to redirect_to(site_page_path(page))
      expect(response).to have_http_status(:moved_permanently)
    end

    it "raises RecordNotFound for unpublished page when visitor is not owner" do
      draft = create(:page, site: site, user: user, publish: false)
      expect { get :show, params: { id: draft.to_param } }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "raises RecordNotFound when page slug does not exist" do
      expect { get :show, params: { id: 'pagina-inexistente-slug' } }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "GET #redirect" do
    it "redirects to news url or site news path" do
      news = Journal::News.create!(
        site: site,
        user: user,
        status: 'published',
        url: 'https://ufg.br',
        i18ns_attributes: [{ locale_id: locale.id, title: 'Externa', text: 'Texto' }]
      )
      get :redirect, params: { id: news.id }
      expect(response).to redirect_to('https://ufg.br')
    end
  end

  describe "GET #sitemap" do
    it "loads published menu components ordered by position" do
      skin = create(:skin, site: site, active: true)
      menu = create(:menu, site: site, position: 1)
      create(:component, skin: skin, name: 'menu', place_holder: 'top', publish: true, settings: { menu_id: menu.id.to_s }.to_s)

      get :sitemap
      expect(response).to have_http_status(:ok)
      expect(assigns(:menus)).to eq([menu])
    end
  end

  describe "GET #frame" do
    it "returns 422 with plain message when URL is invalid or missing" do
      get :frame, params: { url: 'javascript:alert(1)' }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to eq('URL inválida')
    end

    it "blocks loopback SSRF attempts with 422" do
      get :frame, params: { url: 'http://127.0.0.1:8080/internal-status' }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to eq('URL inválida')
    end
  end

  describe "private helpers" do
    it "sort_column defaults to pages.id and check_current_site renders 404 without site" do
      controller.params = ActionController::Parameters.new({})
      expect(controller.send(:sort_column)).to eq('pages.id')

      @request.host = "nonexistent.example.com"
      get :index
      expect(response).to have_http_status(:not_found)
    end
  end
end
