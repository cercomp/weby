require 'spec_helper'
require 'active_support/all'
require 'tempfile'
require File.expand_path('../../../lib/weby/direct_upload_service', __dir__)
require File.expand_path('../../../lib/weby/shrine_bridge', __dir__)
require File.expand_path('../../../lib/weby/antivirus_scanner', __dir__)
require File.expand_path('../../../lib/weby/media_variant_processor', __dir__)
require File.expand_path('../../../lib/weby/direct_upload_promoter', __dir__)

RSpec.describe 'Uploads Wave 2: Direct Upload end-to-end, Multipart, ClamAV quarantine and zero-ImageMagick libvips promotion' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }

  describe Weby::DirectUploadPromoter do
    let(:head_ok) { double('head', content_length: 204_800, content_type: 'image/jpeg', etag: '"abc123"') }

    def build_fake_bucket(existing_keys: [])
      objects = {}
      bucket = double('s3_bucket', name: 'weby-test')
      allow(bucket).to receive(:object) do |key|
        objects[key] ||= begin
          obj = double("s3_obj:#{key}")
          allow(obj).to receive(:head).and_return(head_ok)
          allow(obj).to receive(:exists?) { existing_keys.include?(key) }
          allow(obj).to receive(:copy_from) { existing_keys << key }
          allow(obj).to receive(:delete) { existing_keys.delete(key) }
          allow(obj).to receive(:upload_file) { existing_keys << key }
          allow(obj).to receive(:get) do |response_target:|
            File.binwrite(response_target, "\xFF\xD8\xFF\xE0fakejpeg")
          end
          obj
        end
      end
      [bucket, objects, existing_keys]
    end

    describe '.attach_repository!' do
      let(:repo) do
        Struct.new(
          :id, :site_id, :direct_upload_key, :archive_file_name,
          :archive_content_type, :archive_file_size, :archive_updated_at,
          :archive_data
        ).new(10, 2, nil, nil, nil, nil, nil, {}).tap do |r|
          def r.max_file_size_bytes; 20 * 1024 * 1024; end
        end
      end

      it 'populates Shrine metadata and performs S3 server-side copy (0 bytes in Puma) when ClamAV is unavailable' do
        staging_key = 'tmp/uploads/2/repository/uuid-1/campus.jpg'
        bucket, _objects, existing = build_fake_bucket(existing_keys: [staging_key])
        allow(Weby::AntivirusScanner).to receive(:available?).and_return(false)

        verified = described_class.attach_repository!(repo, key: staging_key, site_id: 2, bucket: bucket)

        expect(verified[:byte_size]).to eq(204_800)
        expect(repo.direct_upload_key).to eq(staging_key)
        expect(repo.archive_file_name).to eq('campus.jpg')
        expect(repo.archive_data['id']).to eq('2/o/campus.jpg')
        expect(repo.archive_data['status']).to eq('promoting')
        expect(existing).to include('up/2/o/campus.jpg')
      end

      it 'keeps file quarantined in tmp/uploads when ClamAV is enabled (does not copy to public /up/)' do
        staging_key = 'tmp/uploads/2/repository/uuid-2/edital.jpg'
        bucket, _objects, existing = build_fake_bucket(existing_keys: [staging_key])
        allow(Weby::AntivirusScanner).to receive(:available?).and_return(true)

        described_class.attach_repository!(repo, key: staging_key, site_id: 2, bucket: bucket)

        expect(repo.archive_data['status']).to eq('quarantined')
        expect(existing).not_to include('up/2/o/edital.jpg')
      end
    end

    describe '.promote!' do
      let(:repo_record) do
        state = { 'id' => '2/o/foto.jpg', 'staging_key' => 'tmp/uploads/2/repository/u1/foto.jpg', 'status' => 'quarantined' }
        rec = double(
          'repository',
          id: 99,
          site_id: 2,
          class: double(name: 'Repository'),
          archive_file_name: 'foto.jpg',
          archive_content_type: 'image/jpeg',
          image?: true,
          archive: double('archive')
        )
        allow(rec).to receive(:archive_data) { state }
        allow(rec).to receive(:update_column) { |_col, val| state = val }
        rec
      end

      it 'rejects cross-site staging keys' do
        bucket, = build_fake_bucket
        expect {
          described_class.promote!(repo_record, staging_key: 'tmp/uploads/999/repository/u1/foto.jpg', bucket: bucket)
        }.to raise_error(Weby::DirectUploadPromoter::PromotionError)
      end

      it 'blocks and cleans up infected uploads when ClamAV detects malware' do
        staging_key = 'tmp/uploads/2/repository/u1/foto.jpg'
        bucket, _objects, existing = build_fake_bucket(existing_keys: [staging_key])
        allow(Weby::AntivirusScanner).to receive(:available?).and_return(true)
        allow(Weby::AntivirusScanner).to receive(:scan_file).and_return({ status: :infected, detail: 'Eicar-Test-Signature' })

        res = described_class.promote!(repo_record, staging_key: staging_key, bucket: bucket)

        expect(res[:status]).to eq(:infected)
        expect(existing).not_to include(staging_key)
        expect(existing).not_to include('up/2/o/foto.jpg')
        expect(repo_record.archive_data['status']).to eq('infected')
      end

      it 'promotes clean upload, generates libvips variants without ImageMagick reprocess!, and cleans up staging' do
        staging_key = 'tmp/uploads/2/repository/u1/foto.jpg'
        bucket, _objects, existing = build_fake_bucket(existing_keys: [staging_key])
        allow(Weby::AntivirusScanner).to receive(:available?).and_return(true)
        allow(Weby::AntivirusScanner).to receive(:scan_file).and_return({ status: :clean, detail: 'OK' })
        allow(Weby::MediaVariantProcessor).to receive(:vips_available?).and_return(true)
        expect(repo_record.archive).not_to receive(:reprocess!)
        expect(Weby::MediaVariantProcessor).to receive(:generate_variants_from_file!).and_return({
          raster: %i[t m g],
          webp: %i[t m g]
        })

        res = described_class.promote!(repo_record, staging_key: staging_key, bucket: bucket)

        expect(res[:status]).to eq(:promoted)
        expect(existing).to include('up/2/o/foto.jpg')
        expect(existing).not_to include(staging_key)
        expect(repo_record.archive_data['status']).to eq('promoted')
        expect(repo_record.archive_data).not_to have_key('staging_key')
      end
    end
  end

  describe 'Weby::MediaVariantProcessor libvips raster + WebP generation' do
    it 'formats extension-aware vipsthumbnail options (.jpg, .png, .webp)' do
      jpg_cmd = Weby::MediaVariantProcessor.build_vipsthumbnail_cmd('/tmp/a.jpg', '/tmp/t.jpg', '160x160#')
      expect(jpg_cmd).to eq(['vipsthumbnail', '/tmp/a.jpg', '--size', '160x160', '--crop', 'attention', '--output', '/tmp/t.jpg[Q=80,strip]'])

      png_cmd = Weby::MediaVariantProcessor.build_vipsthumbnail_cmd('/tmp/a.png', '/tmp/m.png', '400x300')
      expect(png_cmd).to eq(['vipsthumbnail', '/tmp/a.png', '--size', '400x300', '--output', '/tmp/m.png[strip]'])
    end

    it 'generates both raster and WebP variants from local source file and uploads to S3 bucket' do
      uploaded_keys = []
      bucket = double('s3_bucket')
      allow(bucket).to receive(:object) do |key|
        obj = double("s3_obj:#{key}")
        allow(obj).to receive(:upload_file) { uploaded_keys << key }
        obj
      end

      saved_data = nil
      repo = double(
        'repository',
        id: 7,
        site_id: 2,
        class: double(name: 'Repository'),
        archive_file_name: 'banner.jpg',
        archive_file_size: 50_000,
        archive_content_type: 'image/jpeg',
        archive_data: { 'id' => '2/o/banner.jpg' },
        archive: double('archive', options: { storage: :s3 })
      )
      allow(repo).to receive(:update_column) { |_col, val| saved_data = val }
      allow(Weby::MediaVariantProcessor).to receive(:vips_available?).and_return(true)
      allow(Weby::MediaVariantProcessor).to receive(:run_vipsthumbnail) do |_src, out, _size|
        File.binwrite(out, 'mocked-image-bytes')
        true
      end

      Tempfile.create(['src', '.jpg']) do |tmp|
        tmp.write('source-bytes')
        tmp.flush

        res = Weby::MediaVariantProcessor.generate_variants_from_file!(
          repo, :archive, tmp.path, generate_webp: true, bucket: bucket
        )

        expect(res[:raster]).to match_array(%i[t m g])
        expect(res[:webp]).to match_array(%i[t m g])
        expect(uploaded_keys).to include('up/2/t/banner.jpg', 'up/2/m/banner.jpg', 'up/2/g/banner.jpg', 'up/2/t/banner.webp', 'up/2/m/banner.webp', 'up/2/g/banner.webp')
        expect(saved_data['webp_styles']).to eq(%w[g m t])
      end
    end
  end

  describe 'Wave 2 integration across backend and frontend assets' do
    it 'wires PromoteDirectUploadJob and direct_upload_key in models and controllers' do
      expect(File.read(File.join(repo_root, 'app/jobs/promote_direct_upload_job.rb'))).to include('Weby::DirectUploadPromoter.promote!')
      expect(File.read(File.join(repo_root, 'app/controllers/sites/admin/repositories_controller.rb'))).to include('PromoteDirectUploadJob.perform_later')
      expect(File.read(File.join(repo_root, 'app/controllers/sites/admin/album_photos_controller.rb'))).to include('PromoteDirectUploadJob.perform_later')
      expect(File.read(File.join(repo_root, 'app/models/repository.rb'))).to include('validate_direct_upload_metadata')
      expect(File.read(File.join(repo_root, 'app/models/album_photo.rb'))).to include('validate_direct_upload_metadata')
    end

    it 'wires WebyUploader direct PUT, multipart (>5MB), FIFO queue and URL.createObjectURL in frontend' do
      uploader_js = File.read(File.join(repo_root, 'app/assets/javascripts/weby_uploader.js'))
      expect(uploader_js).to include('uploadMultipart')
      expect(uploader_js).to include('uploadFile')
      expect(uploader_js).to include('/admin/uploads/multipart_init')
      expect(uploader_js).to include('/admin/uploads/multipart_complete')
      expect(uploader_js).to include('attachDialogForm')

      repo_js = File.read(File.join(repo_root, 'app/assets/javascripts/repositories.new.js'))
      expect(repo_js).to include('MAX_CONCURRENT_UPLOADS = 4')
      expect(repo_js).to include('URL.createObjectURL')
      expect(repo_js).to include('URL.revokeObjectURL')
      expect(repo_js).to include('direct_upload_key')

      album_js = File.read(File.join(repo_root, 'app/assets/javascripts/albums.photos.js'))
      expect(album_js).to include('direct_upload_key')
      expect(album_js).to include("scope: 'album'")

      dialog_erb = File.read(File.join(repo_root, 'app/views/sites/admin/repositories/_repository_search.html.erb'))
      expect(dialog_erb).to include("javascript_include_tag('weby_uploader'")
      expect(dialog_erb).to include("weby_direct_dialog: 'true'")
    end
  end
end
