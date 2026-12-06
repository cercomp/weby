require 'rails_helper'

RSpec.describe Weby::AlbumZipService do
  let(:locale) { Locale.first || create(:locale, name: 'pt-BR') }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }
  let(:album) do
    a = Album.new(
      site: site,
      user: user,
      publish: true,
      slug: 'album-zip-service',
      skip_photos_limit_validation: true,
      i18ns_attributes: [{ locale_id: locale.id, title: 'Album Zip Service' }]
    )
    a.save(validate: false)
    a
  end

  subject(:service) { described_class.new(album) }

  describe '#zip_filename and #version' do
    it 'generates sanitized filename and deterministic version' do
      expect(service.zip_filename).to eq('album-zip-service.zip')
      expect(service.version).to match(/\A\d+_\d+_\d+\z/)
    end
  end

  describe '#enqueue_if_needed! and #status' do
    let(:fake_redis) { instance_double(Redis) }

    before do
      ActiveJob::Base.queue_adapter.enqueued_jobs.clear
      allow(Weby).to receive(:redis).and_return(fake_redis)
      allow(fake_redis).to receive(:get).and_return(nil)
      allow(fake_redis).to receive(:set).and_return(true)
      allow(fake_redis).to receive(:del).and_return(1)
    end

    it 'returns ready without enqueuing when ZIP is already cached' do
      allow(service).to receive(:cached_ready?).and_return(true)

      result = service.enqueue_if_needed!

      expect(result).to eq(status: 'ready', enqueued: false)
      expect(ActiveJob::Base.queue_adapter.enqueued_jobs).to be_empty
    end

    it 'acquires Redis lock and enqueues GenerateAlbumZipJob on first click' do
      allow(service).to receive(:cached_ready?).and_return(false)

      result = service.enqueue_if_needed!

      expect(result).to eq(status: 'processing', enqueued: true)
      expect(ActiveJob::Base.queue_adapter.enqueued_jobs.size).to eq(1)
      enqueued = ActiveJob::Base.queue_adapter.enqueued_jobs.first
      expect(enqueued[:job]).to eq(GenerateAlbumZipJob)
      expect(enqueued[:args]).to eq([album.id, service.version])
    end

    it 'does not enqueue duplicate job when Redis lock is already held' do
      allow(service).to receive(:cached_ready?).and_return(false)
      allow(fake_redis).to receive(:set).with(anything, '1', nx: true, ex: described_class::LOCK_TTL).and_return(false)
      allow(fake_redis).to receive(:get).and_return({ status: 'processing' }.to_json)

      result = service.enqueue_if_needed!

      expect(result).to eq(status: 'processing', enqueued: false)
      expect(ActiveJob::Base.queue_adapter.enqueued_jobs).to be_empty
    end
  end

  describe '#build_zip_for!' do
    let(:sample_file) { Rails.root.join('app/assets/images/mime_list/png.png').to_s }
    let(:fake_redis) { instance_double(Redis) }

    before do
      allow(Weby).to receive(:redis).and_return(fake_redis)
      allow(fake_redis).to receive(:set).and_return(true)
      allow(fake_redis).to receive(:del).and_return(1)
    end

    after do
      FileUtils.rm_f(service.local_cache_path)
    end

    it 'builds local cached zip and releases lock when S3 is not configured' do
      allow(service).to receive(:s3_configured?).and_return(false)
      allow(service).to receive(:source_entries).and_return([[sample_file, 'album/png.png']])

      expect(service.build_zip_for!(service.version)).to be(true)
      expect(File.exist?(service.local_cache_path)).to be(true)
      expect(File.binread(service.local_cache_path, 2)).to eq('PK')
      expect(fake_redis).to have_received(:del).at_least(:once)
    end

    it 'uploads zip to S3 cache prefix and cleans up stale S3 caches when S3 is configured' do
      fake_source_obj = instance_double(Aws::S3::Object)
      allow(fake_source_obj).to receive(:get).and_yield(File.binread(sample_file))
      fake_dest_obj = instance_double(Aws::S3::Object, upload_file: true)
      old_cache_obj = instance_double(
        Aws::S3::ObjectSummary,
        key: "up/#{site.id}/albums/#{album.id}/cache/album_old_0_0.zip",
        delete: true
      )
      current_cache_obj = instance_double(
        Aws::S3::ObjectSummary,
        key: service.s3_cache_key,
        delete: true
      )
      fake_bucket = instance_double(Aws::S3::Bucket)
      allow(fake_bucket).to receive(:object).with(service.s3_cache_key).and_return(fake_dest_obj)
      allow(fake_bucket).to receive(:objects)
        .with(prefix: "up/#{site.id}/albums/#{album.id}/cache/album_")
        .and_return([old_cache_obj, current_cache_obj])

      allow(service).to receive(:s3_configured?).and_return(true)
      allow(service).to receive(:s3_bucket).and_return(fake_bucket)
      allow(service).to receive(:source_entries).and_return([[fake_source_obj, 'album/png.png']])

      expect(service.build_zip_for!(service.version)).to be(true)
      expect(fake_dest_obj).to have_received(:upload_file).with(
        end_with(service.zip_filename),
        content_type: 'application/zip'
      )
      expect(old_cache_obj).to have_received(:delete)
      expect(current_cache_obj).not_to have_received(:delete)
    end

    it 'marks status as failed and releases lock on error' do
      allow(service).to receive(:source_entries).and_return([])

      expect { service.build_zip_for!(service.version) }.to raise_error(Errno::ENOENT)
      expect(fake_redis).to have_received(:set).with(anything, include('"status":"failed"'), ex: 300)
      expect(fake_redis).to have_received(:del).at_least(:once)
    end
  end

  describe '#presigned_download_url' do
    it 'requests presigned attachment URL from S3 cache object' do
      fake_obj = instance_double(Aws::S3::Object)
      allow(fake_obj).to receive(:presigned_url).and_return('https://s3.example/signed.zip')
      fake_bucket = instance_double(Aws::S3::Bucket)
      allow(fake_bucket).to receive(:object).with(service.s3_cache_key).and_return(fake_obj)

      allow(service).to receive(:s3_configured?).and_return(true)
      allow(service).to receive(:s3_bucket).and_return(fake_bucket)

      expect(service.presigned_download_url).to eq('https://s3.example/signed.zip')
      expect(fake_obj).to have_received(:presigned_url).with(
        :get,
        expires_in: described_class::PRESIGNED_URL_TTL,
        response_content_disposition: include('attachment', 'album-zip-service.zip')
      )
    end
  end

  describe '.purge_caches_for and #cleanup_stale_caches!' do
    let(:old_local_zip) { described_class::LOCAL_CACHE_DIR.join("#{site.id}_#{album.id}_old_0_0.zip") }
    let(:current_local_zip) { service.local_cache_path }

    after do
      FileUtils.rm_f(old_local_zip)
      FileUtils.rm_f(current_local_zip)
    end

    it 'removes only obsolete local cache files while preserving the active version' do
      FileUtils.mkdir_p(described_class::LOCAL_CACHE_DIR)
      File.write(old_local_zip, 'old')
      File.write(current_local_zip, 'current')

      allow(service).to receive(:s3_configured?).and_return(false)

      deleted = service.cleanup_stale_caches!

      expect(deleted).to eq(1)
      expect(File.exist?(old_local_zip)).to be(false)
      expect(File.exist?(current_local_zip)).to be(true)
    end

    it 'purges all local cache files when keep_version is nil (album destroyed)' do
      FileUtils.mkdir_p(described_class::LOCAL_CACHE_DIR)
      File.write(old_local_zip, 'old')
      File.write(current_local_zip, 'current')

      deleted = described_class.purge_caches_for(
        site_id: site.id,
        album_id: album.id,
        keep_version: nil,
        use_s3: false
      )

      expect(deleted).to eq(2)
      expect(File.exist?(old_local_zip)).to be(false)
      expect(File.exist?(current_local_zip)).to be(false)
    end

    it 'does not raise when S3 cleanup encounters an error' do
      fake_bucket = instance_double(Aws::S3::Bucket)
      allow(fake_bucket).to receive(:objects).and_raise(Aws::S3::Errors::ServiceError.new(nil, 'transient'))

      expect do
        deleted = described_class.purge_caches_for(
          site_id: site.id,
          album_id: album.id,
          keep_version: service.version,
          bucket: fake_bucket,
          use_s3: true
        )
        expect(deleted).to eq(0)
      end.not_to raise_error
    end
  end
end
