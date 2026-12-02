require "rails_helper"

describe Sites::Admin::ActivityRecordsController do
  let(:user) { create(:user, is_admin: true) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let!(:record) { create(:activity_record, user_id: user.id, site_id: site.id) }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  context "GET #index" do
    before { get :index }

    it "assigns @activity_records" do
      expect(assigns(:activity_records)).to include(record)
    end

    it "renders the :index view" do
      expect(response).to render_template(:index)
    end
  end

  context "GET #show" do
    before { get :show, params: { id: record.id } }

    it "assigns @activity_record" do
      expect(assigns(:activity_record)).to eq(record)
    end

    it "renders the :show view" do
      expect(response).to render_template(:show)
    end
  end
end
