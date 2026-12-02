require "rails_helper"

describe NotificationsController do
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }

  before do
    @request.host = "#{site.name}.example.com"
  end

  describe "GET #index" do
    it "redirects when user is not signed in" do
      get :index
      expect(response).to redirect_to(root_path)
    end

    it "lists notifications filtered by search and renders list partial for XHR" do
      sign_in user
      n1 = create(:notification, user: user, title: 'Alerta Importante', body: 'Corpo 1')
      n2 = create(:notification, user: user, title: 'Outro Aviso', body: 'Corpo 2')

      get :index, params: { search: 'Importante' }, xhr: true

      expect(response).to have_http_status(:ok)
      expect(assigns(:notifications)).to contain_exactly(n1)
      expect(assigns(:notifications)).not_to include(n2)
      expect(response).to render_template(partial: '_list')
    end
  end

  describe "GET #show" do
    it "assigns @notification and marks it as read for current_user" do
      notification = create(:notification, user: user, body: 'Corpo 1')
      other = create(:notification, user: user, body: 'Corpo 2')
      user.update_column(:unread_notifications, "#{notification.id},#{other.id}")
      sign_in user

      get :show, params: { id: notification.id }

      expect(response).to have_http_status(:ok)
      expect(assigns(:notification)).to eq(notification)
      expect(user.reload.unread_notifications_array).to eq([other.id])
    end
  end

  describe "POST #mark_as_read" do
    it "clears all unread notifications and redirects to notifications_path" do
      n1 = create(:notification, user: user, body: 'Corpo 1')
      user.update_column(:unread_notifications, n1.id.to_s)
      sign_in user

      post :mark_as_read

      expect(response).to redirect_to(notifications_path)
      expect(user.reload.unread_notifications_array).to be_empty
    end
  end

  describe "#set_as_read" do
    it "removes a specific notification or clears all when nil is passed" do
      n1 = create(:notification, user: user, body: 'Corpo 1')
      n2 = create(:notification, user: user, body: 'Corpo 2')
      user.update_column(:unread_notifications, "#{n1.id},#{n2.id}")
      sign_in user
      allow(controller).to receive(:current_user).and_return(user)

      controller.send(:set_as_read, n1)
      expect(user.reload.unread_notifications_array).to eq([n2.id])

      controller.send(:set_as_read, nil)
      expect(user.reload.unread_notifications_array).to be_empty
    end
  end
end
