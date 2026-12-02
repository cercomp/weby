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
  end
end
