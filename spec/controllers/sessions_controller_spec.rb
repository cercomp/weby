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

  describe "LDAP institutional email discovery (DT-06)" do
    it "resolves ldap_email without NameError when email_domain and attr_eduperson are configured" do
      ldap_entry = {
        'uid' => ['servidor_novo'],
        'mail' => ['servidor@sub.ufg.br'],
        'eduperson' => ['outro@gmail.com'],
        'givenName' => ['Maria'],
        'sn' => ['Silva']
      }
      ldap_client = instance_double(Net::LDAP, bind: true, search: [ldap_entry])

      allow(Weby::Settings::Ldap).to receive(:host).and_return('ldap.local')
      allow(Weby::Settings::Ldap).to receive(:port).and_return('389')
      allow(Weby::Settings::Ldap).to receive(:account).and_return('cn=bind')
      allow(Weby::Settings::Ldap).to receive(:account_password).and_return('secret')
      allow(Weby::Settings::Ldap).to receive(:base).and_return('dc=ufg,dc=br')
      allow(Weby::Settings::Ldap).to receive(:attr_login).and_return('uid')
      allow(Weby::Settings::Ldap).to receive(:attr_mail).and_return('mail')
      allow(Weby::Settings::Ldap).to receive(:attr_eduperson).and_return('eduperson')
      allow(Weby::Settings::Ldap).to receive(:attr_firstname).and_return('givenName')
      allow(Weby::Settings::Ldap).to receive(:attr_lastname).and_return('sn')
      allow(Weby::Settings::Ldap).to receive(:email_domain).and_return('ufg.br')
      allow(Weby::Settings::Ldap).to receive(:force_ldap_login).and_return('false')
      allow(Net::LDAP).to receive(:new).and_return(ldap_client)

      expect do
        post :create, params: { user: { auth: 'servidor_novo', password: 'secret' } }
      end.not_to raise_error

      expect(session[:ldap_email]).to eq('servidor@sub.ufg.br')
      expect(response).to render_template(:new)
    end
  end
end
