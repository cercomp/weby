require "rails_helper"

describe Sites::Admin::Menus::MenuItemsController do
  let(:user) { create(:user, is_admin: true) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let(:menu) { create(:menu, site_id: site.id) }
  let!(:menu_item) { create(:menu_item, menu: menu) }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "GET #index" do
    it "will redirect to site_admin_menus_path" do
      get :index, params: { menu_id: menu.id }
      expect(response).to redirect_to(site_admin_menus_path(menu: menu.id))
    end
  end

  describe "GET #show" do
    it "will redirect to site_admin_menus_path" do
      get :show, params: { menu_id: menu.id, id: menu_item.id }
      expect(response).to redirect_to(site_admin_menus_path(menu: menu.id))
    end
  end

  describe "GET #new" do
    it "assigns @menu_item and @menu_item_parent" do
      get :new, params: { menu_id: menu.id, parent_id: menu_item.id }
      expect(response).to have_http_status(:ok)
      expect(assigns(:menu_item)).to be_a_new(MenuItem)
      expect(assigns(:menu_item_parent)).to eq(menu_item)
    end
  end

  describe "GET #edit" do
    it "assigns @menu_item and renders :edit" do
      get :edit, params: { menu_id: menu.id, id: menu_item.id }
      expect(assigns(:menu_item)).to eq(menu_item)
      expect(response).to render_template(:edit)
    end
  end

  describe "POST #create" do
    it "creates menu item and redirects to site_admin_menus_path" do
      expect do
        post :create, params: {
          menu_id: menu.id,
          menu_item: {
            url: 'https://ufg.br',
            publish: true,
            i18ns_attributes: [{ locale_id: locale.id, title: 'Link UFG' }]
          }
        }
      end.to change(MenuItem, :count).by(1)

      expect(response).to redirect_to(site_admin_menus_path(menu: menu.id))
    end
  end

  describe "PUT #update" do
    it "updates menu item and redirects to site_admin_menus_path" do
      put :update, params: {
        menu_id: menu.id,
        id: menu_item.id,
        menu_item: { url: 'https://cercomp.ufg.br' }
      }
      expect(menu_item.reload.url).to eq('https://cercomp.ufg.br')
      expect(response).to redirect_to(site_admin_menus_path(menu: menu.id))
    end
  end

  describe "DELETE #destroy" do
    it "destroys menu item and redirects to site_admin_menus_path" do
      expect do
        delete :destroy, params: { menu_id: menu.id, id: menu_item.id }
      end.to change(MenuItem, :count).by(-1)

      expect(response).to redirect_to(site_admin_menus_path(menu: menu.id))
    end
  end

  describe "POST #change_order" do
    it "reorders menu items and returns 200" do
      second = create(:menu_item, menu: menu, position: 2)
      post :change_order, params: { menu_id: menu.id, id: second.id, menu_item: { second.id.to_s => menu_item.id.to_s, menu_item.id.to_s => 'root' } }
      expect(response).to have_http_status(:ok)
      expect(second.reload.parent_id).to eq(menu_item.id)
    end
  end

  describe "POST #change_menu" do
    it "moves item to new_menu_id and clears parent_id" do
      other_menu = create(:menu, site_id: site.id)
      post :change_menu, params: { menu_id: menu.id, id: menu_item.id, new_menu_id: other_menu.id }
      expect(response).to have_http_status(:ok)
      expect(menu_item.reload.menu_id).to eq(other_menu.id)
      expect(menu_item.parent_id).to be_nil
    end
  end

  describe "private helpers" do
    it "get_current_menu and resource load @menu and @menu_item" do
      controller.params = ActionController::Parameters.new(menu_id: menu.id, id: menu_item.id)
      controller.send(:get_current_menu)
      expect(assigns(:menu)).to eq(menu)
      expect(controller.send(:resource)).to eq(menu_item)
    end
  end
end
