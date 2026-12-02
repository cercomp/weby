require "rails_helper"

describe ProfilesController do
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }

  before do
    @request.host = "#{site.name}.example.com"
  end

  it "GET #show assigns @profile and published @news" do
    news = Journal::News.create!(
      site: site,
      user: user,
      status: 'published',
      date_begin_at: 1.hour.ago,
      i18ns_attributes: [{ locale_id: locale.id, title: 'Noticia Perfil', text: 'Texto' }]
    )
    draft = Journal::News.create!(
      site: site,
      user: user,
      status: 'draft',
      i18ns_attributes: [{ locale_id: locale.id, title: 'Rascunho', text: 'Texto' }]
    )

    get :show, params: { id: user.login }

    expect(response).to have_http_status(:ok)
    expect(assigns(:profile)).to eq(user)
    expect(assigns(:news)).to include(news)
    expect(assigns(:news)).not_to include(draft)
  end

  it "GET #history assigns @history ordered by created_at desc" do
    older = UserLoginHistory.create!(user: user, login_ip: '127.0.0.1', browser: 'Chrome', created_at: 2.days.ago)
    newer = UserLoginHistory.create!(user: user, login_ip: '127.0.0.2', browser: 'Firefox', created_at: 1.hour.ago)

    get :history, params: { id: user.login }

    expect(response).to have_http_status(:ok)
    expect(assigns(:history).to_a).to eq([newer, older])
  end

  describe "GET #edit" do
    it "allows profile owner to access edit" do
      sign_in user
      get :edit, params: { id: user.login }

      expect(response).to have_http_status(:ok)
      expect(assigns(:profile)).to eq(user)
    end

    it "redirects non-owner with error flash" do
      other = create(:user, is_admin: false)
      sign_in other

      get :edit, params: { id: user.login }

      expect(response).to redirect_to(profile_path(user.login))
      expect(flash[:error]).to be_present
    end
  end

  it "PUT #update" do
    sign_in user

    patch :update, params: { id: user.login, user: { login: "newlogin", email: "email@updated.com" } }

    expect(response).to redirect_to(profile_path('newlogin'))
    expect(flash[:success]).to be_present
  end
end
