require "rails_helper"

describe Admin::SitesController do
  let(:user) { create(:user, is_admin: true) }
  let!(:locale) { create(:locale) }
  let!(:first_site) { create(:site, name: "site", title: "Site", locales: [locale]) }

  before { sign_in user }

  describe "GET #index" do
    before { get :index }

    it "assigns @sites" do
      expect(assigns(:sites)).to include(first_site)
    end

    it "renders the :index view" do
      expect(response).to render_template(:index)
    end
  end

  describe "GET #new" do
    before { get :new }

    it "assigns @site" do
      expect(assigns(:site)).to be_a_new(Site)
    end

    it "renders the :new view" do
      expect(response).to render_template(:new)
    end
  end

  describe "GET #edit" do
    before { get :edit, params: { id: first_site.id } }

    it "assigns @site" do
      expect(assigns(:site)).to eq(first_site)
    end

    it "renders the :edit template" do
      expect(response).to render_template(:edit)
    end
  end

  describe "POST #create" do
    context "when valid" do
      it "creates site, seeds roles, and redirects to site_admin_skins_url" do
        expect do
          post :create, params: { site: { name: "test_site", title: "Test Site", per_page: "10", locale_ids: [locale.id] } }
        end.to change(Site, :count).by(1)

        created = Site.last
        expect(created.roles).not_to be_empty
        expect(response).to redirect_to("http://#{created.name}.test.host/admin/skins")
      end
    end

    context "when invalid" do
      before { post :create, params: { site: { name: "", title: "" } } }

      it "will render :new view" do
        expect(response).to render_template(:new)
      end
    end
  end

  describe "PUT #update" do
    context "when valid" do
      before { put :update, params: { id: first_site.id, site: { title: "Updated Site" } } }

      it "will redirect to edit path" do
        expect(response).to redirect_to(edit_admin_site_path(first_site.id))
      end
    end

    context "when invalid" do
      before { put :update, params: { id: first_site.id, site: { name: "", title: "" } } }

      it "will render :edit view" do
        expect(response).to render_template(:edit)
      end
    end
  end

  describe "private helpers" do
    it "sort_column whitelists Site columns and defaults to id" do
      controller.params = ActionController::Parameters.new(sort: 'name')
      expect(controller.send(:sort_column)).to eq('name')

      controller.params = ActionController::Parameters.new(sort: 'invalid_col')
      expect(controller.send(:sort_column)).to eq('id')
    end

    it "load_subsites assigns active subsites to @sites" do
      subsite = create(:site, name: "subsite", title: "Sub", parent_id: first_site.id, status: "active", locales: [locale])
      controller.instance_variable_set(:@site, first_site)
      controller.send(:load_subsites)
      expect(assigns(:sites)).to include(subsite)
    end
  end
end
