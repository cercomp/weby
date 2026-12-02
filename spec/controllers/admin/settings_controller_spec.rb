require "rails_helper"

describe Admin::SettingsController do
  let(:admin) { create(:user, is_admin: true) }

  before { sign_in admin }

  describe "GET #index" do
    it "assigns @settings and @execs and renders :index" do
      get :index

      expect(response).to have_http_status(:ok)
      expect(assigns(:settings)).not_to be_nil
      expect(assigns(:execs)).to be_an(Array)
      expect(response).to render_template(:index)
    end
  end

  describe "PUT #index" do
    it "updates enabled settings and sets flash[:success]" do
      put :index, params: {
        settings: [
          { name: 'per_page_default', value: '30', enabled: '1', group: 'weby' }
        ]
      }

      expect(response).to have_http_status(:ok)
      expect(Setting.find_by!(name: 'per_page_default').value).to eq('30')
      expect(flash[:success]).to be_present
    end
  end
end
