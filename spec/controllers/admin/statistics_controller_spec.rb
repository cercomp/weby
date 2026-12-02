require "rails_helper"

describe Admin::StatisticsController do
  let(:admin) { create(:user, is_admin: true) }

  before { sign_in admin }

  describe "GET #index" do
    it "assigns @years and @months and renders :index for HTML" do
      get :index

      expect(response).to have_http_status(:ok)
      expect(assigns(:years)).to be_an(Array)
      expect(assigns(:months)).to be_an(Array)
      expect(response).to render_template(:index)
    end

    it "returns monthly stats JSON when type is month" do
      get :index, params: { type: 'month', filter_year: Time.current.year.to_s, metric: 'views' }, format: :json

      expect(response).to have_http_status(:ok)
      expect { JSON.parse(response.body) }.not_to raise_error
    end
  end
end
