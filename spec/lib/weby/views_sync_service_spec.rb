require 'rails_helper'

RSpec.describe Weby::ViewsSyncService do
  let(:locale) { Locale.first || create(:locale, name: 'pt-BR') }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }
  let(:album) do
    a = Album.new(
      site: site,
      user: user,
      publish: true,
      slug: 'views-sync-album',
      skip_photos_limit_validation: true,
      i18ns_attributes: [{ locale_id: locale.id, title: 'Views Sync Album' }]
    )
    a.save(validate: false)
    a
  end
  let(:photo) do
    p = AlbumPhoto.new(album: album, user: user, view_count: 5)
    p.save(validate: false)
    p
  end

  describe '.pending_counts' do
    it 'fetches buffered Redis counts in a single hmget call' do
      fake_redis = instance_double(Redis)
      allow(Weby).to receive(:redis).and_return(fake_redis)
      allow(fake_redis).to receive(:hmget).with('weby:views:album_photos', photo.id.to_s, '999999').and_return(['4', nil])

      result = described_class.pending_counts('weby:views:album_photos', [photo.id, 999_999])

      expect(result).to eq(photo.id => 4, 999_999 => 0)
    end
  end

  describe '.increment_photo_view!' do
    it 'increments Redis buffer and returns combined total when Redis is present' do
      fake_redis = instance_double(Redis)
      allow(Weby).to receive(:redis).and_return(fake_redis)
      allow(fake_redis).to receive(:hincrby).with('weby:views:album_photos', photo.id.to_s, 1).and_return(3)

      expect(described_class.increment_photo_view!(photo)).to eq(8)
    end

    it 'increments view_count directly in PostgreSQL when Redis is unavailable' do
      allow(Weby).to receive(:redis).and_return(nil)

      expect(described_class.increment_photo_view!(photo)).to eq(6)
      expect(photo.reload.view_count).to eq(6)
    end
  end

  describe '.sync_all!' do
    it 'flushes buffered Redis counters into PostgreSQL view_count' do
      fake_redis = instance_double(Redis)
      allow(Weby).to receive(:redis).and_return(fake_redis)
      allow(fake_redis).to receive(:hgetall).and_return({})
      allow(fake_redis).to receive(:hgetall).with('weby:views:album_photos').and_return({ photo.id.to_s => '7' }, {})
      allow(fake_redis).to receive(:hincrby).with('weby:views:album_photos', photo.id.to_s, -7).and_return(0)

      summary = described_class.sync_all!

      expect(summary).to eq('AlbumPhoto' => 7)
      expect(photo.reload.view_count).to eq(12)
    end
  end
end
