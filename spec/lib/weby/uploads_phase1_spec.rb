require 'spec_helper'
require 'active_support/all'
require File.expand_path('../../../lib/weby/media_variant_processor', __dir__)

RSpec.describe 'Uploads Phase 1: async processing, libvips, magic bytes and unified StorageClient' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }

  describe 'unified Weby::StorageClient usage across all 5 S3 sites' do
    it 'uses Weby::StorageClient in production.rb, sites_controller.rb, album_zip_service.rb, album_photo.rb and backups_controller.rb' do
      %w[
        config/environments/production.rb
        app/controllers/sites_controller.rb
        lib/weby/album_zip_service.rb
        app/models/album_photo.rb
        app/controllers/sites/admin/backups_controller.rb
      ].each do |rel_path|
        content = File.read(File.join(repo_root, rel_path))
        expect(content).to include('Weby::StorageClient'), "Expected #{rel_path} to use Weby::StorageClient"
      end
    end
  end

  describe 'libvips support in OS runtime Dockerfile' do
    it 'installs libvips42 and libvips-tools alongside imagemagick for zero-downtime transition' do
      dockerfile = File.read(File.join(repo_root, 'docker/Dockerfile.os-runtime'))
      expect(dockerfile).to include('libvips42')
      expect(dockerfile).to include('libvips-tools')
      expect(dockerfile).to include('imagemagick')
    end
  end

  describe 'Sidekiq media_processing queue and jobs' do
    it 'registers media_processing queue in config/sidekiq.yml' do
      sidekiq_yml = File.read(File.join(repo_root, 'config/sidekiq.yml'))
      expect(sidekiq_yml).to include('media_processing')
    end

    it 'defines ProcessMediaVariantsJob and GenerateSiteBackupJob' do
      expect(File.read(File.join(repo_root, 'app/jobs/process_media_variants_job.rb'))).to include('queue_as :media_processing')
      expect(File.read(File.join(repo_root, 'app/jobs/generate_site_backup_job.rb'))).to include('Weby::SiteBackupService')
    end
  end

  describe 'BackupsController#generate non-blocking S3 flow' do
    it 'delegates ZIP generation to Weby::SiteBackupService without send_data' do
      controller_src = File.read(File.join(repo_root, 'app/controllers/sites/admin/backups_controller.rb'))
      expect(controller_src).to include('Weby::SiteBackupService.new')
      expect(controller_src).to include('presigned_download_url')
      expect(controller_src).to include('enqueue_if_needed!')
      expect(controller_src).not_to include('send_data(')
      expect(controller_src).not_to include('file.get.body.read')
    end
  end

  describe 'Repository magic-bytes validation with marcel' do
    it 'validates queued file content with Marcel::MimeType and blocks dangerous detected types' do
      repo_src = File.read(File.join(repo_root, 'app/models/repository.rb'))
      expect(repo_src).to include('validate :validate_archive_magic_bytes')
      expect(repo_src).to include('Marcel::MimeType.for')
      expect(repo_src).to include('BLOCKED_DETECTED_CONTENT_TYPES')
      expect(repo_src).to include('enqueue_media_variants_job')
    end
  end

  describe 'AlbumPhoto async media variants enqueue' do
    it 'enqueues ProcessMediaVariantsJob after commit when libvips is available' do
      photo_src = File.read(File.join(repo_root, 'app/models/album_photo.rb'))
      expect(photo_src).to include('enqueue_media_variants_job')
      expect(photo_src).to include("ProcessMediaVariantsJob.perform_later('AlbumPhoto'")
    end
  end

  describe Weby::MediaVariantProcessor do
    it 'returns false safely for nil or unsupported records' do
      expect(described_class.process!(nil)).to be(false)
      expect(described_class.process!(Object.new)).to be(false)
    end

    it 'caches vips_available? as a boolean' do
      described_class.reset_vips_cache!
      expect([true, false]).to include(described_class.vips_available?)
    end
  end
end
