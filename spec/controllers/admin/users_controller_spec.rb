require "rails_helper"

describe Admin::UsersController do
  let(:first_user) { FactoryBot.create(:user, is_admin: true) }
  let(:_user) { FactoryBot.create(:user) }

  before { sign_in first_user }

  describe "GET #index" do
    render_views
    let!(:second_user) { FactoryBot.create(:user) }
    before { get :index }

    it "assigns @users and renders pagination successfully" do
      expect(assigns(:users)).to include(first_user, second_user)
      expect(response).to render_template(:index)
      expect(response.status).to eq(200)
    end
  end

  describe "GET #new" do
    before { get :new }

    it "assigns @user" do
      expect(assigns(:user)).to be_a_new(User)
    end

    it "renders the :new view" do
      expect(response).to render_template(:new)
    end
  end

  describe "GET #show" do
    before { get :show, :id => first_user.id }

    it "assigns @user" do
      expect(assigns(:user)).to eq(first_user)
    end

    it "renders the :show view" do
      expect(response).to render_template(:show)
    end
  end

  describe "GET #show" do
    before { get :show, :id => first_user.id }

    it "assigns @user" do
      expect(assigns(:user)).to eq(first_user)
    end

    it "renders the :edit view" do
      expect(response).to render_template(:show)
    end
  end

  describe "POST #create" do
    context "when valid" do
      before do
        post :create, params: {
          user: {
            login: "newusername",
            email: "newemail@example.com",
            first_name: "New",
            last_name: "User",
            password: "Password1",
            password_confirmation: "Password1"
          }
        }
      end

      it "will redirect to admin_user path" do
        expect(response).to redirect_to(admin_user_path(User.find_by!(login: "newusername")))
      end

      it "will set flash[:success]" do
        expect(flash[:success]).to be_present
      end
    end

    context "when invalid" do
      before { post :create, :user => { :login => "", :email => "" } }

      it "will render :new view" do
        expect(response).to render_template(:new)
      end

      it "will set flash[:error]" do
        expect(flash[:error]).to be_present
      end
    end
  end

  describe "PUT #update" do
    before { patch :update, id: _user, user: { :login => "updated", :email => "email@updated.com" } }

    it "will set flash[:success]" do
      expect(flash[:success]).to eq ' Conta atualizada, um email foi enviado para confirmar o novo endereço de email'
    end
  end

  describe "DELETE #destroy" do
    before { delete :destroy, params: { id: _user.id } }

    it "will redirect to admin_users_path" do
      expect(response).to redirect_to(admin_users_path)
    end

    it "will set flash[:success]" do
      expect(flash[:success]).to be_present
    end
  end

  describe "POST #change_roles" do
    it "assigns global roles to selected users and redirects to manage_roles" do
      global_role = create(:role, site_id: nil)
      post :change_roles, params: { user: { id: _user.id }, role_ids: [global_role.id] }

      expect(_user.reload.roles).to contain_exactly(global_role)
      expect(response).to redirect_to(action: "manage_roles")
    end
  end

  describe "GET #manage_roles" do
    it "assigns global-role non-admin users and global roles" do
      global_role = create(:role, site_id: nil)
      non_admin = create(:user, is_admin: false)
      non_admin.roles << global_role

      get :manage_roles

      expect(response).to have_http_status(:ok)
      expect(assigns(:site_users)).to include(non_admin)
      expect(assigns(:roles)).to include(global_role)
    end
  end

  describe "private helpers" do
    it "sort_column whitelists User columns and defaults to id" do
      controller.params = ActionController::Parameters.new(sort: 'login')
      expect(controller.send(:sort_column)).to eq('login')

      controller.params = ActionController::Parameters.new(sort: 'nonexistent')
      expect(controller.send(:sort_column)).to eq('id')
    end

    it "toggle_attribute! toggles boolean column via PUT #toggle" do
      target = create(:user, is_admin: false)
      put :toggle, params: { id: target.id, field: 'is_admin' }, format: :json

      expect(response).to have_http_status(:ok)
      expect(target.reload.is_admin).to eq(true)
    end
  end

  describe "audit logging (ActivityRecord)" do
    it "logs granted_global_admin and revoked_global_admin when toggling is_admin" do
      target = create(:user, is_admin: false)

      expect {
        put :toggle, params: { id: target.id, field: 'is_admin' }, format: :json
      }.to change(ActivityRecord, :count).by(1)

      grant_log = ActivityRecord.order(:id).last
      expect(grant_log.note).to eq('granted_global_admin')
      expect(grant_log.loggeable).to eq(target)
      expect(grant_log.user).to eq(first_user)
      expect(grant_log.differences['is_admin']).to eq(['Não', 'Sim'])

      expect {
        put :toggle, params: { id: target.id, field: 'is_admin' }, format: :json
      }.to change(ActivityRecord, :count).by(1)

      revoke_log = ActivityRecord.order(:id).last
      expect(revoke_log.note).to eq('revoked_global_admin')
      expect(revoke_log.differences['is_admin']).to eq(['Sim', 'Não'])
    end

    it "logs unconfirmed_user and confirmed_user when toggling confirmed_at" do
      target = create(:user, confirmed_at: Time.current)

      expect {
        put :toggle, params: { id: target.id, field: 'confirmed_at' }, format: :json
      }.to change(ActivityRecord, :count).by(1)
      expect(ActivityRecord.order(:id).last.note).to eq('unconfirmed_user')

      expect {
        put :toggle, params: { id: target.id, field: 'confirmed_at' }, format: :json
      }.to change(ActivityRecord, :count).by(1)
      expect(ActivityRecord.order(:id).last.note).to eq('confirmed_user')
    end

    it "logs changed_global_roles when global roles change" do
      role = create(:role, site_id: nil, name: 'Suporte Global')
      target = create(:user, is_admin: false)

      expect {
        post :change_roles, params: { user: { id: target.id }, role_ids: [role.id] }
      }.to change(ActivityRecord, :count).by(1)

      log = ActivityRecord.order(:id).last
      expect(log.note).to eq('changed_global_roles')
      expect(log.loggeable).to eq(target)
      expect(log.differences['global_roles']).to eq(['', 'Suporte Global'])
    end

    it "logs auto_locked_user and unlocked_user when locked_at changes" do
      target = create(:user)

      expect {
        target.update!(locked_at: Time.current)
      }.to change(ActivityRecord, :count).by(1)
      expect(ActivityRecord.order(:id).last.note).to eq('auto_locked_user')

      expect {
        target.update!(locked_at: nil)
      }.to change(ActivityRecord, :count).by(1)
      expect(ActivityRecord.order(:id).last.note).to eq('unlocked_user')
    end
  end
end
