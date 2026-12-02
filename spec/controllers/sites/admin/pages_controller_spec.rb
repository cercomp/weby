require "rails_helper"

describe Sites::Admin::PagesController do
  let(:user) { create(:user, is_admin: true) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let!(:page) { create(:page, site: site, user: user) }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "GET #index" do
    before { get :index }

    it "assigns @pages" do
      expect(assigns(:pages)).to include(page)
    end
  end

  describe "GET #show" do
    before { get :show, params: { id: page.id } }

    it "assigns @page" do
      expect(assigns(:page)).to eq(page)
    end

    it "renders :show view" do
      expect(response).to render_template(:show)
    end
  end

  describe "GET #new" do
    before { get :new }

    it "assigns @page" do
      expect(assigns(:page)).to be_a_new(Page)
    end

    it "renders the :new view" do
      expect(response).to render_template(:new)
    end
  end

  describe "GET #edit" do
    before { get :edit, params: { id: page.id } }

    it "assigns @page" do
      expect(assigns(:page)).to eq(page)
    end

    it "renders the :edit view" do
      expect(response).to render_template(:edit)
    end
  end

  describe "POST #create" do
    it "creates page and redirects to site_admin_page_path" do
      expect do
        post :create, params: {
          page: {
            publish: true,
            i18ns_attributes: [{ locale_id: locale.id, title: "Test Title", text: "Body" }]
          }
        }
      end.to change(Page, :count).by(1)

      expect(response).to redirect_to(site_admin_page_path(Page.last))
    end
  end

  describe "PUT #update" do
    before do
      put :update, params: {
        id: page.id,
        page: { i18ns_attributes: [{ id: page.i18ns.first.id, locale_id: locale.id, title: "Updated Title" }] }
      }
    end

    it "will redirect to site_admin_page_path" do
      expect(response).to redirect_to(site_admin_page_path(page.reload))
    end
  end

  describe "DELETE #destroy" do
    it "moves active page to recycle bin and redirects to site_admin_pages_path" do
      delete :destroy, params: { id: page.id }

      expect(page.reload.deleted_at).not_to be_nil
      expect(response).to redirect_to(site_admin_pages_path)
    end
  end

  describe "GET #recycle_bin and PUT #recover" do
    it "lists trashed pages and recovers a trashed page" do
      page.trash
      get :recycle_bin
      expect(assigns(:pages)).to include(page)

      put :recover, params: { id: page.id }
      expect(page.reload.deleted_at).to be_nil
      expect(response).to redirect_to(recycle_bin_site_admin_pages_path)
    end
  end

  describe "private helpers" do
    it "get_pages filters pages and sort_column defaults to pages.id" do
      controller.params = ActionController::Parameters.new(search: page.title)
      expect(controller.send(:get_pages)).to include(page)
      expect(controller.send(:sort_column)).to eq('pages.id')
    end
  end
end
