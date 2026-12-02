require "rails_helper"

describe Admin::NotificationsController do
  let(:user) { FactoryBot.create(:user, is_admin: true) }
  let!(:notifi) { FactoryBot.create(:notification, body: "Body") }

  before { sign_in user }

  describe "GET #index" do
    before { get :index }

    it "should populate an array with all notifications" do
      expect(assigns(:notifications)).to eq([notifi])
    end

    it "renders the :index view" do
      expect(response).to render_template(:index)
    end
  end

  describe "GET #new" do
    before { get :new }

    it "assigns @notification" do
      expect(assigns(:notification)).to be_a_new(Notification)
    end

    it "renders the :new view" do
      expect(response).to render_template(:new)
    end
  end

  describe "GET #show" do
    before { get :show, :id => notifi.id }

    it "assigns @notification" do
      expect(assigns(:notification)).to eq(notifi)
    end

    it "renders the :edit view" do
      expect(response).to render_template(:show)
    end
  end

  describe "GET #show" do
    before { get :show, :id => notifi.id }

    it "assigns @notification" do
      expect(assigns(:notification)).to eq(notifi)
    end

    it "renders the :show view" do
      expect(response).to render_template(:show)
    end
  end

  describe "POST #create" do
    context "when valid" do
      before { post :create, params: { notification: { title: "Title", body: "Body" } } }

      it "will redirect to notification path" do
        expect(response).to redirect_to(admin_notification_path(Notification.last))
      end

      it "will set flash[:notice]" do
        expect(flash[:notice]).to be_present
      end

      it "will record activity" do
        expect(ActivityRecord.where(loggeable: Notification.last, note: 'created_notification')).to exist
      end
    end

    context "when not valid" do
      before { post :create, notification: { title: "Title", body: "" } }

      it "will render :new view" do
        expect(response).to render_template(:new)
      end

      it "will set flash[:alert]" do
        expect(flash[:alert]).to be_present
      end
    end
  end

  describe "PUT #update" do
    context "when success" do
      before { put :update, notification: { title: "Updated Body", body: "Updated Body" },
               id: notifi.id }

      it "will redirect to notification path" do
        expect(response).to redirect_to admin_notification_path(notifi)
      end
    end

    context "when not success" do
      before { put :update, params: { id: notifi.id, notification: { title: "", body: "" } } }

      it "will set flash[:alert]" do
        expect(flash[:alert]).to be_present
      end

      it "will render :edit template" do
        expect(response).to render_template(:edit)
      end
    end
  end

  describe "DELETE #destroy" do
    before { delete :destroy, :id => notifi.id }

    it "will redirect to notifications path" do
      expect(response).to redirect_to admin_notifications_path
    end
  end
end
