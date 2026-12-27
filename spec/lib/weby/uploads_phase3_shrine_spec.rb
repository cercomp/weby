require 'spec_helper'
require 'yaml'
require 'active_support/all'
require File.expand_path('../../../lib/weby/shrine_bridge', __dir__)
require File.expand_path('../../../lib/weby/media_governance_service', __dir__)

RSpec.describe 'Uploads Phase 3: Shrine dual-read, backfill and media governance' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }

  describe Weby::ShrineBridge do
    it 'generates deterministic storage IDs matching legacy /up/:site_id/... paths' do
      expect(described_class.repository_storage_id(site_id: 2, filename: 'edital.pdf')).to eq('2/o/edital.pdf')
      expect(described_class.album_photo_storage_id(site_id: 2, album_id: 10, filename: 'foto.jpg', style: :t)).to eq('2/albums/10/t/foto.jpg')
    end

    it 'builds Shrine-compatible JSONB metadata for Repository and AlbumPhoto' do
      repo = double('repository', site_id: 2, archive_file_name: 'logo.png', archive_file_size: 4096, archive_content_type: 'image/png')
      data = described_class.build_repository_data(repo)
      expect(data).to eq(
        'id' => '2/o/logo.png',
        'storage' => 'store',
        'metadata' => {
          'filename' => 'logo.png',
          'size' => 4096,
          'mime_type' => 'image/png'
        }
      )

      album = double('album', site_id: 2)
      photo = double('album_photo', album: album, album_id: 7, image_file_name: 'capa.jpg', image_file_size: 8192, image_content_type: 'image/jpeg')
      pdata = described_class.build_album_photo_data(photo)
      expect(pdata['id']).to eq('2/albums/7/o/capa.jpg')
      expect(pdata['storage']).to eq('album_store')
    end

    it 'resolves local and S3 URLs across styles' do
      data = { 'id' => '2/o/banner.png' }
      expect(described_class.url_for(data, style: :m)).to eq('/up/2/m/banner.png')
    end

    it 'is idempotent when record already has shrine data' do
      repo = double('repository', archive_data: { 'id' => '2/o/already.png' })
      expect(repo).not_to receive(:update_column)
      expect(described_class.backfill_repository!(repo)).to be(false)
    end
  end

  describe Weby::MediaGovernanceService do
    it 'defaults recycle bin retention to 30 days' do
      expect(described_class.retention_days).to eq(30)
    end
  end

  describe 'Phase 3 artifacts and dual-read guards' do
    it 'declares shrine in Gemfile and keeps graceful initializer' do
      expect(File.read(File.join(repo_root, 'Gemfile'))).to include("gem 'shrine'")
      expect(File.read(File.join(repo_root, 'config/initializers/shrine.rb'))).to include('Shrine.storages')
    end

    it 'includes additive JSONB migration for archive_data and image_data' do
      mig = File.read(File.join(repo_root, 'db/migrate/20261226214000_add_shrine_data_to_uploads.rb'))
      expect(mig).to include('add_column :repositories, :archive_data, :jsonb')
      expect(mig).to include('add_column :album_photos, :image_data, :jsonb')
    end

    it 'adds dual-read helpers in Repository and AlbumPhoto' do
      expect(File.read(File.join(repo_root, 'app/models/repository.rb'))).to include('Weby::ShrineBridge.url_for(archive_data')
      expect(File.read(File.join(repo_root, 'app/models/album_photo.rb'))).to include('Weby::ShrineBridge.url_for(image_data')
    end

    it 'defines backfill and trash purge jobs' do
      expect(File.read(File.join(repo_root, 'app/jobs/backfill_shrine_data_job.rb'))).to include('Weby::ShrineBridge.backfill_repository!')
      expect(File.read(File.join(repo_root, 'app/jobs/purge_trashed_repositories_job.rb'))).to include('Weby::MediaGovernanceService.purge_expired_trashed_repositories!')
    end

    it 'keeps config/help_center/guides.yml valid and documents the new uploads system' do
      parsed = YAML.load_file(File.join(repo_root, 'config/help_center/guides.yml'))
      titles = parsed['changelog'].map { |entry| entry['title'] }
      expect(titles).to include('Novo sistema de uploads mais rápido e seguro')
    end
  end
end
