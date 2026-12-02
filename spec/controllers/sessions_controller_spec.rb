require "rails_helper"

describe SessionsController do
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }

  before do
    @request.env['devise.mapping'] = Devise.mappings[:user]
    @request.host = "#{site.name}.example.com"
  end

  describe "record_login" do
    it "creates a UserLoginHistory entry on database sign in" do
      allow(Weby::Settings::Ldap).to receive(:host).and_return(nil)

      expect do
        post :create, params: { user: { auth: user.login, password: 'Admin1' } }
      end.to change(UserLoginHistory, :count).by(1)

      history = UserLoginHistory.last
      expect(history.user_id).to eq(user.id)
      expect(history.login_ip).to be_present
    end
  end

  describe "store_location" do
    it "stores back_url in session[:return_to] before new session" do
      get :new, params: { back_url: '/admin/pages' }

      expect(session[:return_to]).to eq('/admin/pages')
    end
  end
end
