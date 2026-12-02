require "rails_helper"

describe Sites::Admin::StylesController do
  let(:user) { FactoryBot.create(:user, is_admin: true) }
  let(:locale) { FactoryBot.create(:locale) }
  let(:site) { FactoryBot.create(:site, locales: [locale]) }
  let(:skin) { FactoryBot.create(:skin, site_id: site.id, active: true) }
  let(:first_style) { FactoryBot.create(:style, skin_id: skin.id) }
  let(:new_site) { FactoryBot.create(:site, locales: [locale]) }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end


  describe "GET #index" do
    before { get :index }

    it "renders the :index view" do
      expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-styles'))
    end
  end

  describe "GET #show" do
    before { get :show, :id => first_style.id }

    it "assigns @style" do
      expect(assigns(:style)).to eq(first_style)
    end

    it "renders the :show view" do
      expect(response).to render_template("show")
    end
  end

  describe "GET #new" do
    before do
      get :new
    end

    it "assigns @style" do
      expect(assigns(:style)).to be_a_new(Style)
    end

    it "renders the :new view" do
      expect(response).to render_template("new")
    end
  end

  describe "POST #create" do
    context "when valid" do
      before { post :create, style: { :name => "Style", :skin_id => skin.id } }

      it "will redirect to" do
        expect(response).to redirect_to edit_site_admin_skin_style_path(skin, assigns(:style), subdomain: site.name)
      end

      it "will set flash[:notice]" do
        expect(flash[:success]).to be_present
      end
    end

    context "when invalid" do
      before { post :create, style: { :name => "", :skin_id => skin.id } }

      it "will render the :new view" do
        expect(response).to render_template("new")
      end
    end
  end

  describe "PUT #update" do
    context "when valid" do
      before { put :update, style: { :name => "New name" }, :id => first_style.id }

      it "will redirect to site_admin_skins_path" do
        expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-styles'))
      end

      it "will set flash[:success]" do
        expect(flash[:success]).to be_present
      end
    end

    context "when invalid" do
      before { put :update, style: { :name => "" }, :id => first_style.id }

      it "will render the :edit view" do
        expect(response).to render_template(:edit)
      end
    end
  end

  describe "DELETE #destroy" do
    before { delete :destroy, :id => first_style.id }

    it "will set flash[:success]" do
      expect(flash[:success]).to be_present
    end
  end

  describe "follow" do
    it "will follow a style from another site with the same theme" do
      other_skin = create(:skin, site: new_site, theme: skin.theme, active: true)
      other_style = create(:style, skin: other_skin, name: "Global Style", css: "body{}")

      expect do
        put :follow, params: { id: other_style.id }
      end.to change(skin.styles, :count).by(1)

      expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-styles', others: true))
      expect(flash[:success]).to be_present
    end
  end

  describe "unfollow" do
    it "will unfollow a followed style" do
      other_skin = create(:skin, site: new_site, theme: skin.theme, active: true)
      other_style = create(:style, skin: other_skin, name: "Global Style", css: "body{}")
      followed = create(:style, skin: skin, style_id: other_style.id, name: nil)

      expect do
        delete :unfollow, params: { id: followed.id }
      end.to change(Style, :count).by(-1)

      expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-styles'))
    end
  end

  describe "copy" do
    context "when valid" do
      it "will copy a style from another site and set flash[:success]" do
        other_skin = create(:skin, site: new_site, theme: skin.theme, active: true)
        other_style = create(:style, skin: other_skin, name: "Copied", css: ".x{}")

        expect do
          put :copy, params: { id: other_style.id }
        end.to change(skin.styles, :count).by(1)

        expect(flash[:success]).to be_present
        expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-styles'))
      end
    end

    context "when invalid" do
      before { put :copy, params: { id: first_style.id } }

      it "will set flash[:error]" do
        expect(flash[:error]).to be_present
      end

      it "will redirect to site_admin_skins_path" do
        expect(response).to redirect_to(site_admin_skin_path(skin, anchor: 'tab-styles'))
      end
    end
  end

  describe "sort" do
    it "will allow sorting the styles" do
      sec_style = create(:style, skin_id: skin.id)

      post :sort, params: { skin_id: skin.id, sort_style: [first_style.id, sec_style.id] }

      expect(response).to have_http_status(:ok)
      expect(sec_style.reload.position).to eq(1)
      expect(first_style.reload.position).to eq(2)
    end
  end
end
