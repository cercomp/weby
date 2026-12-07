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

    it 'uploads zip to S3 cache prefix and cleans up stale new and legacy S3 caches when S3 is configured' do
      fake_source_obj = instance_double(Aws::S3::Object)
      allow(fake_source_obj).to receive(:get).and_yield(File.binread(sample_file))
      fake_dest_obj = instance_double(Aws::S3::Object, upload_file: true)
      old_cache_obj = instance_double(
        Aws::S3::ObjectSummary,
        key: "cache/albums/#{site.id}/#{album.id}/album_old_0_0.zip",
        delete: true
      )
      legacy_cache_obj = instance_double(
        Aws::S3::ObjectSummary,
        key: "up/#{site.id}/albums/#{album.id}/cache/album_legacy_0_0.zip",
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
        .with(prefix: "cache/albums/#{site.id}/#{album.id}/album_")
        .and_return([old_cache_obj, current_cache_obj])
      allow(fake_bucket).to receive(:objects)
        .with(prefix: "up/#{site.id}/albums/#{album.id}/cache/album_")
        .and_return([legacy_cache_obj])

      allow(service).to receive(:s3_configured?).and_return(true)
      allow(service).to receive(:s3_bucket).and_return(fake_bucket)
      allow(service).to receive(:source_entries).and_return([[fake_source_obj, 'album/png.png']])

      expect(service.s3_cache_key).to start_with("cache/albums/#{site.id}/#{album.id}/album_")
      expect(service.build_zip_for!(service.version)).to be(true)
      expect(fake_dest_obj).to have_received(:upload_file).with(
        end_with(service.zip_filename),
        content_type: 'application/zip'
      )
      expect(old_cache_obj).to have_received(:delete)
      expect(legacy_cache_obj).to have_received(:delete)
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

  describe 'TTL expiration (1 day default), .purge_expired_caches! and .schedule_expired_cleanup!' do
    let(:expired_local_zip) { described_class::LOCAL_CACHE_DIR.join("#{site.id}_#{album.id}_expired_0_0.zip") }
    let(:fresh_local_zip) { service.local_cache_path }

    after do
      FileUtils.rm_f(expired_local_zip)
      FileUtils.rm_f(fresh_local_zip)
      ENV.delete('ALBUM_ZIP_CACHE_TTL_DAYS')
    end

    it 'defaults cache TTL to 1 day and falls back safely on invalid ENV values' do
      ENV.delete('ALBUM_ZIP_CACHE_TTL_DAYS')
      expect(described_class.cache_ttl_days).to eq(1)
      expect(described_class.cache_ttl_seconds).to eq(1.day.to_i)

      ENV['ALBUM_ZIP_CACHE_TTL_DAYS'] = '7'
      expect(described_class.cache_ttl_days).to eq(7)

      ENV['ALBUM_ZIP_CACHE_TTL_DAYS'] = '0'
      expect(described_class.cache_ttl_days).to eq(1)
    end

    it 'treats cached local and S3 ZIP files older than 1 day as not ready' do
      FileUtils.mkdir_p(described_class::LOCAL_CACHE_DIR)
      File.write(fresh_local_zip, 'zip')
      allow(service).to receive(:s3_configured?).and_return(false)

      expect(service.cached_ready?).to be(true)

      File.utime(2.days.ago.to_time, 2.days.ago.to_time, fresh_local_zip)
      expect(service.cached_ready?).to be(false)

      stale_s3_obj = instance_double(Aws::S3::Object, exists?: true, last_modified: 25.hours.ago)
      fresh_s3_obj = instance_double(Aws::S3::Object, exists?: true, last_modified: 2.hours.ago)
      fake_bucket = instance_double(Aws::S3::Bucket)
      allow(service).to receive(:s3_configured?).and_return(true)
      allow(service).to receive(:s3_bucket).and_return(fake_bucket)

      allow(fake_bucket).to receive(:object).with(service.s3_cache_key).and_return(stale_s3_obj)
      expect(service.cached_ready?).to be(false)

      allow(fake_bucket).to receive(:object).with(service.s3_cache_key).and_return(fresh_s3_obj)
      expect(service.cached_ready?).to be(true)
    end

    it 'purges only expired ZIP objects under cache/albums/ in S3 mode' do
      expired_obj = instance_double(
        Aws::S3::ObjectSummary,
        key: "cache/albums/#{site.id}/#{album.id}/album_old.zip",
        last_modified: 26.hours.ago,
        delete: true
      )
      fresh_obj = instance_double(
        Aws::S3::ObjectSummary,
        key: "cache/albums/#{site.id}/#{album.id}/album_fresh.zip",
        last_modified: 4.hours.ago,
        delete: true
      )
      fake_bucket = instance_double(Aws::S3::Bucket)
      allow(fake_bucket).to receive(:objects)
        .with(prefix: described_class::CACHE_PREFIX_ROOT)
        .and_return([expired_obj, fresh_obj])

      stats = described_class.purge_expired_caches!(bucket: fake_bucket, use_s3: true)

      expect(stats).to eq(scanned: 2, expired: 1, deleted: 1, errors: 0)
      expect(expired_obj).to have_received(:delete)
      expect(fresh_obj).not_to have_received(:delete)
    end

    it 'purges only expired local ZIP caches while honoring dry_run' do
      FileUtils.mkdir_p(described_class::LOCAL_CACHE_DIR)
      File.write(expired_local_zip, 'old')
      File.write(fresh_local_zip, 'fresh')
      File.utime(26.hours.ago.to_time, 26.hours.ago.to_time, expired_local_zip)

      dry_stats = described_class.purge_expired_caches!(use_s3: false, dry_run: true)
      expect(dry_stats).to include(expired: 1, deleted: 0, errors: 0)
      expect(File.exist?(expired_local_zip)).to be(true)

      apply_stats = described_class.purge_expired_caches!(use_s3: false, dry_run: false)
      expect(apply_stats).to include(expired: 1, deleted: 1, errors: 0)
      expect(File.exist?(expired_local_zip)).to be(false)
      expect(File.exist?(fresh_local_zip)).to be(true)
    end

    it 'throttles PurgeExpiredAlbumZipCachesJob scheduling via Redis SET NX EX' do
      fake_redis = instance_double(Redis)
      ActiveJob::Base.queue_adapter.enqueued_jobs.clear
      allow(Weby).to receive(:redis).and_return(fake_redis)
      allow(Rails.application.config.active_job).to receive(:queue_adapter).and_return(:sidekiq)
      allow(fake_redis).to receive(:set)
        .with(described_class::SWEEP_LOCK_KEY, '1', nx: true, ex: described_class.sweep_interval_seconds)
        .and_return(true, false)

      expect(described_class.schedule_expired_cleanup!).to be(true)
      expect(described_class.schedule_expired_cleanup!).to be(false)
      expect(ActiveJob::Base.queue_adapter.enqueued_jobs.size).to eq(1)
      expect(ActiveJob::Base.queue_adapter.enqueued_jobs.first[:job]).to eq(PurgeExpiredAlbumZipCachesJob)
    end
  end
end
