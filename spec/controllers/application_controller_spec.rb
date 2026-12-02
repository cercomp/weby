require "rails_helper"

describe ApplicationController do
  let(:user) { create(:user, is_admin: true) }
  let(:regular_user) { create(:user, is_admin: false) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale], domain: "ufg.br") }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "GET #admin" do
    it "renders admin/admin for authenticated users" do
      get :admin
      expect(response).to have_http_status(:ok)
      expect(response).to render_template("admin/admin")
    end
  end

  describe "choose_layout" do
    it "will set layout" do
      expect(subject.choose_layout).to eq("weby")
    end
  end

  describe "test_permission" do
    it "returns false unless current_user is set" do
      allow(controller).to receive(:current_user).and_return(nil)
      expect(controller.test_permission('pages', :create)).to eq(false)
    end

    it "returns true if current_user is an admin" do
      allow(controller).to receive(:current_user).and_return(user)
      expect(controller.test_permission('pages', :create)).to eq(true)
    end

    it "returns false on skins when site restricts theme for non-global admin" do
      allow(controller).to receive(:current_user).and_return(regular_user)
      site.update!(restrict_theme: true)
      allow(controller).to receive(:current_site).and_return(site)
      expect(controller.test_permission('skins', :index)).to eq(false)
    end
  end

  describe "set_contrast" do
    it "will set no contrast" do
      session[:contrast] = 'no'
      expect(session[:contrast]).to eq('no')
    end
  end

  describe "set_view_types" do
    it "will allow thumbs view" do
      session[:repository_view] = 'thumbs'
      expect(session[:repository_view]).to eq('thumbs')
    end

    it "will allow list view" do
      session[:banners_view] = 'list'
      expect(session[:banners_view]).to eq('list')
    end
  end

  describe "current_site" do
    it "loads site matching subdomain and exposes @site" do
      get :admin
      expect(assigns(:site)).to eq(site)
      expect(controller.current_site).to eq(site)
    end
  end

  describe "set_locale" do
    it "will set locale or use default" do
      session[:locale] = "pt-BR"
      expect(session[:locale]).to eq("pt-BR")
    end
  end

  describe "check_authorization" do
    controller(ApplicationController) do
      def restricted_action
        check_authorization
        render plain: 'allowed' unless performed?
      end
    end

    before do
      routes.draw { get 'restricted_action' => 'anonymous#restricted_action' }
    end

    it "renders admin/access_denied with 403 when unauthorized" do
      sign_in regular_user
      get :restricted_action
      expect(response).to have_http_status(:forbidden)
      expect(response).to render_template('admin/access_denied')
    end
  end

  describe "set_tld_length" do
    it "sets tld_length based on custom site domain when host is external" do
      allow(Weby::Settings::Weby).to receive(:domain).and_return("portal.example.org")
      @request.host = "#{site.name}.ufg.br"
      get :admin
      expect(request.session_options[:tld_length]).to eq(site.domain.split('.').length)
    end
  end

  describe "render_404 and render_500" do
    controller(ApplicationController) do
      def trigger_404
        render_404
      end

      def trigger_500
        render_500(RuntimeError.new("boom"))
      end
    end

    before do
      routes.draw do
        get 'trigger_404' => 'anonymous#trigger_404'
        get 'trigger_500' => 'anonymous#trigger_500'
      end
    end

    it "renders errors/404 with status 404" do
      get :trigger_404
      expect(response).to have_http_status(:not_found)
      expect(response).to render_template("errors/404")
    end

    it "renders errors/500 with status 500" do
      get :trigger_500
      expect(response).to have_http_status(:internal_server_error)
      expect(response).to render_template("errors/500")
    end
  end

  describe "count_click" do
    it "increments click_count on Sticker::Banner and returns 200" do
      expect(Sticker::Banner).to receive(:increment_counter).with(:click_count, '42')
      post :count_click, params: { model: 'banner', id: '42' }
      expect(response).to have_http_status(:ok)
    end
  end

  describe "resource helpers" do
    controller(ApplicationController) do
      def controller_name
        'sites'
      end

      def controller_path
        'sites'
      end
    end

    it "get_resource_ivar and set_resource_ivar read/write @site and resource finds record" do
      controller.params = ActionController::Parameters.new(id: site.id)
      expect(controller.send(:resource)).to eq(site)
      expect(controller.send(:get_resource_ivar)).to eq(site)

      other = create(:site, locales: [locale])
      controller.send(:set_resource_ivar, other)
      expect(controller.send(:get_resource_ivar)).to eq(other)
    end
  end

  describe "admin authorization guards" do
    controller(ApplicationController) do
      before_action :is_admin, only: :check_is_admin
      before_action :global_or_local_admin, only: :check_global_or_local

      def check_is_admin
        render plain: 'ok'
      end

      def check_global_or_local
        render plain: 'ok'
      end
    end

    before do
      routes.draw do
        get 'check_is_admin' => 'anonymous#check_is_admin'
        get 'check_global_or_local' => 'anonymous#check_global_or_local'
      end
    end

    it "is_admin allows admins and redirects non-admins with flash[:error]" do
      get :check_is_admin
      expect(response).to have_http_status(:ok)

      sign_in regular_user
      get :check_is_admin
      expect(response).to redirect_to(admin_path)
      expect(flash[:error]).to be_present
    end

    it "global_or_local_admin allows local admin users on current_site" do
      local_role = create(:role, site_id: site.id, permissions: 'Admin')
      regular_user.roles << local_role
      sign_in regular_user

      get :check_global_or_local
      expect(response).to have_http_status(:ok)
    end
  end

  describe "current_roles_assigned" do
    it "returns [] if current_user does not exist" do
      allow(controller).to receive(:current_user).and_return(nil)
      expect(controller.send(:current_roles_assigned)).to eq([])
    end
  end

  describe "redirect_back_or_default" do
    controller(ApplicationController) do
      def go_back
        redirect_back_or_default(root_path)
      end
    end

    before do
      routes.draw { get 'go_back' => 'anonymous#go_back' }
    end

    it "redirects to session[:return_to] and clears it, or uses default" do
      session[:return_to] = '/custom-target'
      get :go_back
      expect(response).to redirect_to('/custom-target')
      expect(session[:return_to]).to be_nil

      get :go_back
      expect(response).to redirect_to(root_path)
    end
  end

  describe "set_global_vars" do
    controller(ApplicationController) do
      after_action -> { @captured = Weby::Cache.request.dup }

      def check_globals
        render plain: 'ok'
      end
    end

    before do
      routes.draw { get 'check_globals' => 'anonymous#check_globals' }
    end

    it "populates domain, subdomain, and current_user in Weby::Cache.request" do
      get :check_globals
      captured = controller.instance_variable_get(:@captured)
      expect(captured[:domain]).to eq(request.domain)
      expect(captured[:subdomain]).to eq(request.subdomain)
      expect(captured[:current_user]).to eq(user)
    end
  end

  describe "component_is_available" do
    it "checks enabled components and required site extensions" do
      allow(Weby::Components).to receive(:is_enabled?).with('blank').and_return(true)
      expect(controller.send(:component_is_available, 'blank')).to eq(true)

      allow(Weby::Components).to receive(:components).and_return({ news_as_home: { group: :journal } })
      allow(controller).to receive(:current_site).and_return(site)
      expect(controller.send(:component_is_available, 'news_as_home')).to eq(false)
    end
  end

  describe "weby_clear" do
    it "clears Weby::Cache.request and Weby::Settings" do
      Weby::Cache.request[:probe] = 'x'
      expect(Weby::Settings).to receive(:clear)
      controller.send(:weby_clear)
      expect(Weby::Cache.request).to be_empty
    end
  end

  describe "record_activity" do
    it "will correctly save a record" do
      activity = build(:activity_record)
      expect { activity.save }.to change(ActivityRecord, :count).by(1)
    end
  end

  describe "maintenance_mode" do
    controller(ApplicationController) do
      def is_in_admin_context?
        true
      end

      def index
        render plain: 'ok'
      end
    end

    before do
      routes.draw { get 'index' => 'anonymous#index' }
      Setting.create!(name: 'maintenance_mode', value: 'true')
      Weby::Settings.clear
    end

    after do
      Setting.where(name: 'maintenance_mode').delete_all
      Weby::Settings.clear
    end

    it "renders errors/maintenance with layout weby_pages for non-admins" do
      sign_in regular_user
      get :index
      expect(response).to render_template('errors/maintenance')
      expect(response).to render_template(layout: 'weby_pages')
    end
  end

  describe "CSRF exception handling" do
    controller(ApplicationController) do
      def trigger_csrf
        raise ActionController::InvalidAuthenticityToken, "Can't verify CSRF token authenticity."
      end
    end

    before do
      routes.draw do
        post "trigger_csrf" => "anonymous#trigger_csrf"
      end
    end

    it "prioritizes InvalidAuthenticityToken handler over render_500" do
      handler = controller.send(:handler_for_rescue, ActionController::InvalidAuthenticityToken.new)
      expect(handler).not_to be_nil
      expect(handler.name).to eq(:handle_invalid_authenticity_token)
    end

    it "redirects back with flash[:error] on html request" do
      request.env["HTTP_REFERER"] = "/admin/news/new"
      post :trigger_csrf
      expect(response).to redirect_to("/admin/news/new")
      expect(flash[:error]).to be_present
    end

    it "responds with 422 on json request" do
      post :trigger_csrf, format: :json
      expect(response.status).to eq(422)
      expect(JSON.parse(response.body)["error"]).to be_present
    end

    it "prioritizes InvalidCrossOriginRequest handler to render_404" do
      handler = controller.send(:handler_for_rescue, ActionController::InvalidCrossOriginRequest.new)
      expect(handler).not_to be_nil
      expect(handler.name).to eq(:render_404)
    end
  end
end
