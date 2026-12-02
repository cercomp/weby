require "rails_helper"

describe Sites::Admin::RepositoriesController do
  let(:user) { create(:user, is_admin: true) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let!(:file) do
    File.open(Rails.root.join('app/assets/images/mime_list/png.png')) do |f|
      create(:repository, site: site, user: user, description: 'Logo png', archive: f)
    end
  end

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "GET #index" do
    it "assigns @repositories for current site and renders JSON" do
      get :index
      expect(response).to have_http_status(:ok)
      expect(assigns(:repositories)).to include(file)

      get :index, format: :json
      expect(response).to have_http_status(:ok)
      parsed = JSON.parse(response.body)
      expect(parsed['repositories'].size).to eq(1)
    end
  end

  describe "GET #show" do
    it "assigns @repository and renders :show" do
      get :show, params: { id: file.id }
      expect(assigns(:repository)).to eq(file)
      expect(response).to render_template(:show)
    end
  end

  describe "GET #new" do
    before { get :new }

    it "assigns @repository" do
      expect(assigns(:repository)).to be_a_new(Repository)
    end

    it "will render the :new view" do
      expect(response).to render_template(:new)
    end
  end

  describe "POST #create" do
    it "creates repository upload and redirects when valid, or renders :new when invalid" do
      uploaded = fixture_file_upload(Rails.root.join('app/assets/images/mime_list/gif.png'), 'image/png')
      expect do
        post :create, params: { repository: { description: "Nova imagem", archive: uploaded } }
      end.to change(Repository, :count).by(1)

      expect(response).to redirect_to(site_admin_repository_path(Repository.last))

      post :create, params: { repository: { description: "" } }
      expect(response).to render_template(:new)
    end
  end

  describe "PUT #update" do
    it "updates repository description and redirects to show" do
      put :update, params: { id: file.id, repository: { description: "Atualizada" } }

      expect(file.reload.description).to eq("Atualizada")
      expect(response).to redirect_to(site_admin_repository_path(file))
    end
  end

  describe "DELETE #destroy, GET #recycle_bin, PUT #recover" do
    it "trashes file, lists it in recycle_bin, and recovers it" do
      delete :destroy, params: { id: file.id }
      expect(file.reload.deleted_at).not_to be_nil
      expect(response).to redirect_to(site_admin_repositories_path)

      get :recycle_bin
      expect(assigns(:repositories)).to include(file)

      put :recover, params: { id: file.id }
      expect(file.reload.deleted_at).to be_nil
      expect(response).to redirect_to(recycle_bin_site_admin_repositories_path)
    end
  end

  describe "private helpers" do
    it "tests sort_column, check_accept_json, and per_page" do
      controller.params = ActionController::Parameters.new(sort: 'description')
      expect(controller.send(:sort_column)).to eq('description')
      controller.params = ActionController::Parameters.new(sort: 'invalid')
      expect(controller.send(:sort_column)).to eq('id')

      @request.env['HTTP_ACCEPT'] = 'application/json'
      expect(controller.send(:check_accept_json)).to eq('application/json')
      @request.env['HTTP_ACCEPT'] = 'text/html'
      expect(controller.send(:check_accept_json)).to eq('text/plain')

      controller.params = ActionController::Parameters.new(format: 'json')
      expect(controller.send(:per_page)).to eq(50)
    end
  end
end
