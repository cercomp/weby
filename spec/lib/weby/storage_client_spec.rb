require 'spec_helper'
require 'active_support/all'
require File.expand_path('../../../config/initializers/storage_client', __dir__)

RSpec.describe Weby::StorageClient do
  around do |example|
    keys = %w[
      STORAGE_HOST STORAGE_BUCKET STORAGE_ACCESS_KEY STORAGE_ACCESS_SECRET STORAGE_REGION
      STORAGE_HOST_ALBUM STORAGE_BUCKET_ALBUM STORAGE_ACCESS_KEY_ALBUM STORAGE_ACCESS_SECRET_ALBUM
    ]
    saved = keys.index_with { |k| ENV[k] }
    keys.each { |k| ENV.delete(k) }
    example.run
  ensure
    saved.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
  end

  describe '.configured?' do
    it 'returns false when host or bucket is missing' do
      ENV['STORAGE_HOST'] = 's3.example.local'
      expect(described_class.configured?(:default)).to be(false)

      ENV['STORAGE_BUCKET'] = 'weby-uploads'
      expect(described_class.configured?(:default)).to be(true)
    end
  end

  describe '.album_config' do
    it 'falls back to default config when STORAGE_HOST_ALBUM is blank' do
      ENV['STORAGE_HOST'] = 'ceph.example.local'
      ENV['STORAGE_BUCKET'] = 'default-bucket'
      ENV['STORAGE_ACCESS_KEY'] = 'ak'
      ENV['STORAGE_ACCESS_SECRET'] = 'sk'

      cfg = described_class.config_for(:album)
      expect(cfg[:host]).to eq('ceph.example.local')
      expect(cfg[:bucket]).to eq('default-bucket')
    end

    it 'uses dedicated album env vars when STORAGE_HOST_ALBUM is present' do
      ENV['STORAGE_HOST'] = 'ceph.example.local'
      ENV['STORAGE_BUCKET'] = 'default-bucket'
      ENV['STORAGE_HOST_ALBUM'] = 'albums.s3.amazonaws.com'
      ENV['STORAGE_BUCKET_ALBUM'] = 'album-bucket'
      ENV['STORAGE_ACCESS_KEY_ALBUM'] = 'a-ak'
      ENV['STORAGE_ACCESS_SECRET_ALBUM'] = 'a-sk'

      cfg = described_class.config_for(:album)
      expect(cfg[:host]).to eq('albums.s3.amazonaws.com')
      expect(cfg[:bucket]).to eq('album-bucket')
      expect(cfg[:access_key]).to eq('a-ak')
    end
  end

  describe '.paperclip_s3_options' do
    it 'returns empty hash when storage is not configured' do
      expect(described_class.paperclip_s3_options(:default)).to eq({})
    end

    it 'enables force_path_style for Ceph/MinIO hosts and disables it for AWS' do
      ENV['STORAGE_HOST'] = 'ceph.example.local'
      ENV['STORAGE_BUCKET'] = 'weby'
      opts = described_class.paperclip_s3_options(:default)
      expect(opts[:s3_options][:force_path_style]).to be(true)
      expect(opts[:s3_host_alias]).to eq('ceph.example.local/weby')

      ENV['STORAGE_HOST'] = 's3.amazonaws.com'
      ENV['STORAGE_REGION'] = 'sa-east-1'
      aws_opts = described_class.paperclip_s3_options(:default)
      expect(aws_opts[:s3_options][:force_path_style]).to be(false)
      expect(aws_opts[:s3_host_alias]).to eq('weby.s3-sa-east-1.amazonaws.com')
    end
  end

  describe '.max_file_size_bytes' do
    it 'defaults to 20 MB when Weby settings are unavailable' do
      expect(described_class.max_file_size_bytes).to eq(20.megabytes)
    end
  end

  describe 'Phase 0 source guardrails' do
    let(:repo_root) { File.expand_path('../../..', __dir__) }

    it 'removes synchronous reprocess from RepositoriesController#show and metadata-only #update' do
      content = File.read(File.join(repo_root, 'app/controllers/sites/admin/repositories_controller.rb'))
      show_body = content[/def show.*?end/m]
      expect(show_body).not_to include('.reprocess')
      expect(content).to include('if !params[:repository][:archive] && @repository.will_crop?')
    end

    it 'replaces do_not_validate_attachment_file_type with allowlist and size validation in Repository' do
      content = File.read(File.join(repo_root, 'app/models/repository.rb'))
      expect(content).not_to include('do_not_validate_attachment_file_type')
      expect(content).to include('validates_attachment_size :archive')
      expect(content).to include('ALLOWED_ARCHIVE_CONTENT_TYPES')
      expect(content).to include('BLOCKED_ARCHIVE_EXTENSIONS')
    end

    it 'replaces 100 GB default limit in AlbumPhoto with centralized StorageClient limit' do
      content = File.read(File.join(repo_root, 'app/models/album_photo.rb'))
      expect(content).not_to include('107374182400')
      expect(content).to include('Weby::StorageClient.max_file_size_bytes')
      expect(content).to include('Weby::StorageClient.paperclip_s3_options(:album)')
    end

    it 'throttles concurrent album uploads and revokes object URLs in albums.photos.js' do
      content = File.read(File.join(repo_root, 'app/assets/javascripts/albums.photos.js'))
      expect(content).to include('MAX_CONCURRENT_UPLOADS = 4')
      expect(content).to include('URL.createObjectURL')
      expect(content).to include('URL.revokeObjectURL')
    end

    it 'delegates S3 bucket lookup in BackupsController to Weby::StorageClient' do
      content = File.read(File.join(repo_root, 'app/controllers/sites/admin/backups_controller.rb'))
      expect(content).to include('Weby::StorageClient.build_s3_bucket(:default)')
      expect(content).not_to include('Aws::S3::Resource.new')
    end
  end
end
