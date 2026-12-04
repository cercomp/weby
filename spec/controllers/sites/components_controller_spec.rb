require "rails_helper"

describe Sites::ComponentsController do
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let!(:skin) { create(:skin, site: site, active: true) }

  before do
    @request.host = "#{site.name}.example.com"
  end

  describe "GET #show" do
    it "instantiates specialized component for @current_skin" do
      comp = create(:component, skin: skin, name: 'blank', place_holder: 'home', publish: true)

      get :show, params: { id: comp.id }

      expect(response).to have_http_status(:ok)
      expect(assigns(:component).id).to eq(comp.id)
    end

    it "renders front_news component without SQL or eager loading errors" do
      comp = create(:component, skin: skin, name: 'front_news', place_holder: 'home', publish: true)

      get :show, params: { id: comp.id }

      expect(response).to have_http_status(:ok)
    end
  end

  context "with render_views enabled" do
    render_views

    it "renders front_news component partial with published front news" do
      user = create(:user)
      site.update!(status: 'active')
      news = Journal::News.create!(
        site: site,
        user: user,
        status: 'published',
        i18ns_attributes: [{ locale_id: locale.id, title: 'Noticia Capa Cache', summary: 'Resumo', text: 'Corpo' }]
      )
      news.news_sites.create!(site: site, front: true)
      comp = create(:component, skin: skin, name: 'front_news', place_holder: 'home', publish: true)

      get :show, params: { id: comp.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('front_news_component')
      expect(response.body).to include('Noticia Capa Cache')
    end
  end
end
