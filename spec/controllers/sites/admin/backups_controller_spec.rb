require "rails_helper"

describe Sites::Admin::BackupsController do
  let(:user) { create(:user, is_admin: true) }
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }

  before do
    @request.host = "#{site.name}.example.com"
    sign_in user
  end

  describe "GET #index" do
    before { get :index }

    it "renders the :index view" do
      expect(response.headers['Content-Type']).to eq("text/html; charset=utf-8")
    end
  end

  describe "GET #generate" do
    it "exports site backup as a zip archive containing JSON" do
      get :generate, params: { type: 'JSON' }

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq('application/zip')
    ensure
      FileUtils.rm_rf(Rails.root.join('tmp', site.id.to_s))
    end
  end

  describe "POST #import" do
    it "imports JSON site payload and redirects back with success flash" do
      payload = { 'site' => { 'extensions' => [{ 'name' => 'journal' }] } }.to_json
      temp = Tempfile.new(['backup', '.json'])
      temp.write(payload)
      temp.rewind
      upload = Rack::Test::UploadedFile.new(temp.path, 'application/json')

      expect do
        post :import, params: { upload: upload }
      end.to change(site.extensions, :count).by(1)

      expect(flash[:success]).to be_present
      expect(response).to redirect_to(site_admin_backups_path)
    ensure
      temp.close
      temp.unlink
    end

    it "rejects adulterated backup with malicious component payload without executing code (DT-01)" do
      payload = {
        'site' => {
          'skins' => [
            {
              'theme' => 'weby',
              'name' => 'Malicious',
              'root_components' => [
                { 'name' => 'blank', 'place_holder' => 'top', 'settings' => 'system("echo pwned")', 'children' => [] }
              ]
            }
          ]
        }
      }.to_json
      temp = Tempfile.new(['malicious-backup', '.json'])
      temp.write(payload)
      temp.rewind
      upload = Rack::Test::UploadedFile.new(temp.path, 'application/json')

      expect do
        post :import, params: { upload: upload }
      end.not_to change(Component, :count)

      expect(flash[:error]).to be_present
      expect(response).to redirect_to(site_admin_backups_path)
    ensure
      temp.close
      temp.unlink
    end
  end
end
