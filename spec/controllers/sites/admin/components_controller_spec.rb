require "rails_helper"

describe Sites::Admin::ComponentsController do
  let(:user) { create(:user, is_admin: true) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let(:skin) { create(:skin, site_id: site.id, active: true) }
  let!(:first_component) { create(:component, skin_id: skin.id, name: 'blank', place_holder: 'home') }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "GET #index" do
    it "redirects HTML to skin, and exports YAML / JSON" do
      get :index, params: { skin_id: skin.id }
      expect(response).to redirect_to([:site_admin, skin])

      get :index, params: { skin_id: skin.id }, format: :json
      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body).first['id']).to eq(first_component.id)
    end
  end

  describe "GET #show" do
    before { get :show, params: { skin_id: skin.id, id: first_component.id } }

    it "assigns @component" do
      expect(assigns(:component)).to eq(first_component)
    end

    it "will redirect to site_admin_skin_path" do
      expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-layout'))
    end
  end

  describe "GET #new" do
    before { get :new, params: { skin_id: skin.id } }

    it "renders a custom view" do
      expect(response).to render_template(:available_components)
    end
  end

  describe "POST #create" do
    context "when valid" do
      it "creates component and redirects to site_admin_skin_path" do
        expect do
          post :create, params: {
            skin_id: skin.id,
            component: 'blank',
            blank_component: { place_holder: 'home', publish: true, alias: 'Bloco' }
          }
        end.to change(Component, :count).by(1)

        expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-layout'))
      end
    end

    context "when invalid" do
      before do
        post :create, params: {
          skin_id: skin.id,
          component: 'blank',
          blank_component: { place_holder: '' }
        }
      end

      it "will render the :new view" do
        expect(response).to render_template(:new)
      end
    end
  end

  describe "PUT #update" do
    context "when valid" do
      before do
        put :update, params: {
          skin_id: skin.id,
          id: first_component.id,
          component: 'blank',
          blank_component: { alias: 'Atualizado' }
        }
      end

      it "will redirect to site_admin_skin_path" do
        expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-layout'))
      end
    end

    context "when invalid" do
      before do
        put :update, params: {
          skin_id: skin.id,
          id: first_component.id,
          component: 'blank',
          blank_component: { place_holder: '' }
        }
      end

      it "will render :edit view" do
        expect(response).to render_template(:edit)
      end
    end
  end

  describe "DELETE #destroy" do
    before { delete :destroy, params: { skin_id: skin.id, id: first_component.id } }

    it "will redirect to site_admin_skin_path" do
      expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-layout'))
    end

    it "will set flash[:success]" do
      expect(flash[:success]).to be_present
    end
  end
end
