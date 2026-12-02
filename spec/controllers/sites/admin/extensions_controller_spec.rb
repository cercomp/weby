require "rails_helper"

describe Sites::Admin::ExtensionsController do
  let(:user) { create(:user, is_admin: true) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let!(:extension) { create(:extension, site_id: site.id, name: 'journal') }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "GET #index" do
    before { get :index }

    it "assigns @extensions" do
      expect(assigns(:extensions)).not_to be_nil
    end

    it "will render :index view" do
      expect(response).to render_template(:index)
    end
  end

  describe "GET #new" do
    before { get :new }

    it "assigns @extension" do
      expect(assigns(:extension)).to be_a_new(Extension)
    end

    it "will render :new view" do
      expect(response).to render_template(:new)
    end
  end

  describe "POST #create" do
    context "when valid" do
      it "adds extension to the site and redirects to site_admin_extensions_path" do
        expect do
          post :create, params: { extension: { name: "calendar" } }
        end.to change(site.extensions, :count).by(1)

        expect(response).to redirect_to(site_admin_extensions_path)
      end
    end

    context "when invalid" do
      before { post :create, params: { extension: { name: "" } } }

      it "will render :new view" do
        expect(response).to render_template(:new)
      end
    end
  end

  describe "DELETE #destroy" do
    it "removes extension from the site and redirects to site_admin_extensions_path" do
      expect do
        delete :destroy, params: { id: extension.id }
      end.to change(site.extensions, :count).by(-1)

      expect(response).to redirect_to(site_admin_extensions_path)
    end
  end
end
