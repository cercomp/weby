require 'spec_helper'
require 'active_support/all'
require File.expand_path('../../../lib/weby/direct_upload_service', __dir__)
require File.expand_path('../../../lib/weby/antivirus_scanner', __dir__)

RSpec.describe 'Uploads Phase 4: multipart, responsive WebP, governance UI and ClamAV' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }

  describe 'Weby::DirectUploadService multipart upload' do
    it 'creates multipart presigned part URLs when S3 bucket is configured' do
      mp = double('multipart_upload', id: 'mp-123')
      fake_obj = double('s3_object', initiate_multipart_upload: mp)
      allow(fake_obj).to receive(:presigned_url).and_return('https://s3.example.local/part')
      fake_bucket = double('s3_bucket', object: fake_obj)

      result = Weby::DirectUploadService.create_multipart(
        site_id: 2,
        filename: 'video.mp4',
        content_type: 'video/mp4',
        byte_size: 12 * 1024 * 1024,
        max_bytes: 20 * 1024 * 1024,
        bucket: fake_bucket
      )

      expect(result[:mode]).to eq('s3_multipart')
      expect(result[:upload_id]).to eq('mp-123')
      expect(result[:parts].size).to eq(3)
    end

    it 'exposes multipart_init and multipart_complete routes' do
      routes = File.read(File.join(repo_root, 'config/routes.rb'))
      expect(routes).to include('post :multipart_init')
      expect(routes).to include('post :multipart_complete')
    end
  end

  describe Weby::AntivirusScanner do
    it 'skips gracefully when clamav binary is not installed' do
      allow(described_class).to receive(:available?).and_return(false)
      expect(described_class.scan_file('/tmp/any.pdf')).to eq(status: :skipped, detail: 'clamav_not_installed')
    end

    it 'returns error for missing file when available' do
      allow(described_class).to receive(:available?).and_return(true)
      expect(described_class.scan_file('/tmp/definitely_missing_file_xyz')).to eq(status: :error, detail: 'file_not_found')
    end
  end

  describe 'Responsive WebP helper and Admin Media Governance dashboard' do
    it 'defines weby_responsive_image_tag with <picture>, WebP source and lazy loading' do
      helper_src = File.read(File.join(repo_root, 'app/helpers/repository_helper.rb'))
      expect(helper_src).to include('def weby_responsive_image_tag')
      expect(helper_src).to include("type: 'image/webp'")
      expect(helper_src).to include("loading] ||= 'lazy'")
    end

    it 'wires admin media_governance route, controller, view and sidebar link' do
      expect(File.read(File.join(repo_root, 'config/routes.rb'))).to include('resources :media_governance')
      ctrl = File.read(File.join(repo_root, 'app/controllers/admin/media_governance_controller.rb'))
      expect(ctrl).to include('def purge_expired_trash')
      expect(ctrl).to include('ALLOWED_SORT_COLUMNS')
      expect(ctrl).to include('params[:search]')
      view = File.read(File.join(repo_root, 'app/views/admin/media_governance/index.html.erb'))
      expect(view).to include('Governança de Mídia e Armazenamento')
      expect(view).to include('pagination')
      expect(view).to include('sort_link')
      expect(File.read(File.join(repo_root, 'app/views/layouts/shared/_menu_admin.html.erb'))).to include('admin_media_governance_index_path')
    end
  end
end
