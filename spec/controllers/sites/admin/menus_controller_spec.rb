require "rails_helper"

describe Sites::Admin::MenusController do
  let(:user) { create(:user, is_admin: true) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let!(:menu) { create(:menu, site_id: site.id) }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "GET #index" do
    it "assigns @menus and @menu" do
      get :index, params: { menu: menu.id }

      expect(response).to have_http_status(:ok)
      expect(assigns(:menus)).to include(menu)
      expect(assigns(:menu)).to eq(menu)
    end
  end

  describe "GET #show" do
    before { get :show, params: { id: menu.id } }

    it "will redirect to site_admin_menus_path" do
      expect(response).to redirect_to(site_admin_menus_path(menu: menu.id))
    end
  end

  describe "GET #new" do
    before { get :new }

    it "assigns @menu" do
      expect(assigns(:menu)).to be_a_new(Menu)
    end
  end

  describe "GET #edit" do
    before { get :edit, params: { id: menu.id } }

    it "assigns @menu" do
      expect(assigns(:menu)).to eq(menu)
    end

    it "renders the :edit view" do
      expect(response).to render_template(:edit)
    end
  end

  describe "POST #create" do
    context "when valid" do
      before { post :create, params: { menu: { name: "Novo Menu" } } }

      it "will redirect to site_admin_menus_path" do
        expect(response).to redirect_to(site_admin_menus_path(menu: Menu.last.id))
      end

      it "will set flash[:success]" do
        expect(flash[:success]).to be_present
      end
    end

    context "when invalid" do
      before { post :create, params: { menu: { name: "" } } }

      it "re-renders :new" do
        expect(response).to render_template(:new)
      end
    end
  end

  describe "PUT #update" do
    context "when valid" do
      before { put :update, params: { id: menu.id, menu: { name: "Menu Atualizado" } } }

      it "redirect to site_admin_menus_path" do
        expect(response).to redirect_to(site_admin_menus_path(menu: menu.id))
      end

      it "will set flash[:success]" do
        expect(flash[:success]).to be_present
      end
    end

    context "when invalid" do
      before { put :update, params: { id: menu.id, menu: { name: "" } } }

      it "re-renders :edit" do
        expect(response).to render_template(:edit)
      end
    end
  end

  describe "DELETE #destroy" do
    before { delete :destroy, params: { id: menu.id } }

    it "will redirect to site_admin_menus_path" do
      expect(response).to redirect_to(site_admin_menus_path)
    end

    it "will set flash[:success]" do
      expect(flash[:success]).to be_present
    end
  end
end
