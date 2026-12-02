require "rails_helper"

describe Sites::Admin::UsersController do
  let(:user) { create(:user, is_admin: true) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let!(:site_role) { create(:role, site_id: site.id, name: 'Gestor', permissions: 'Editor') }
  let!(:local_admin_role) { create(:role, site_id: site.id, name: 'Local Admin', permissions: 'Admin') }
  let(:member) { create(:user, is_admin: false) }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "POST #change_roles" do
    it "assigns site roles to user and redirects to manage_roles" do
      post :change_roles, params: { user: { id: member.id }, role_ids: [site_role.id] }

      expect(member.reload.roles.where(site: site)).to contain_exactly(site_role)
      expect(response).to redirect_to(action: "manage_roles")
    end
  end

  describe "POST #create_local_admin_role" do
    it "grants local admin role and redirects to manage_roles" do
      post :create_local_admin_role, params: { user: { id: [member.id] } }

      expect(member.reload.is_local_admin?(site.id)).to be_truthy
      expect(response).to redirect_to(action: "manage_roles", anchor: "adms")
    end
  end

  describe "DELETE #destroy_local_admin_role" do
    it "removes local admin role from user and redirects to manage_roles" do
      member.roles << local_admin_role

      delete :destroy_local_admin_role, params: { id: member.id }

      expect(member.reload.roles.where(id: local_admin_role.id)).to be_empty
      expect(response).to redirect_to(action: "manage_roles", anchor: "adms")
    end
  end

  describe "GET #manage_roles" do
    it "assigns @site_users, @site_admins, @roles, and optional @user" do
      editor = create(:user, is_admin: false)
      editor.roles << site_role
      local_admin = create(:user, is_admin: false)
      local_admin.roles << local_admin_role

      get :manage_roles, params: { user_id: editor.id }

      expect(response).to have_http_status(:ok)
      expect(assigns(:site_users)).to include(editor)
      expect(assigns(:site_admins)).to include(local_admin)
      expect(assigns(:roles)).to contain_exactly(site_role)
      expect(assigns(:user)).to eq(editor)
    end
  end
end
