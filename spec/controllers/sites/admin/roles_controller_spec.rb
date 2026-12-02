require "rails_helper"

describe Sites::Admin::RolesController do
  let(:user) { FactoryBot.create(:user, is_admin: true) }
  let(:locale) { FactoryBot.create(:locale) }
  let(:site) { FactoryBot.create(:site, locales: [locale]) }
  let!(:role) { FactoryBot.create(:role, site_id: site.id) }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "GET #index" do
    before { get :index }

    it "assigns @roles" do
      expect(assigns(:roles)).to include(role)
    end

    it "renders the :index view" do
      expect(response).to render_template(:index)
    end
  end

  describe "GET #edit" do
    before { get :edit, params: { id: role.id } }

    it "assigns @role" do
      expect(assigns(:role)).to eq(role)
    end

    it "renders the :edit view" do
      expect(response).to render_template(:edit)
    end
  end

  describe "GET #new" do
    before { get :new }

    it "assigns @role" do
      expect(assigns(:role)).to be_a_new(Role)
    end

    it "renders the :new view" do
      expect(response).to render_template(:new)
    end
  end

  describe "POST #create" do
    context "when success" do
      before { post :create, role: { :name => "Role" } }

      it "will redirect to site_admin_roles_path" do
        expect(response).to redirect_to(site_admin_roles_path)
      end
    end
  end

  describe "PUT #update" do
    context "when success" do
      before { put :update, role: { :name => "New Name" }, :id => role.id }

      it "will redirect to site_admin_roles_path" do
        expect(response).to redirect_to(site_admin_roles_path)
      end
    end
  end

  describe "DELETE #destroy" do
    before(:each) {
      request.env["HTTP_REFERER"] = "back"
    }

    it "will redirect to :back" do
      delete :destroy, :id => role.id
      expect(response).to redirect_to "back"
    end
  end
end
