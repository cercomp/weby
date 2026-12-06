# frozen_string_literal: true

require 'rails_helper'

RSpec.describe CleanupAlbumZipCacheJob, type: :job do
  let(:locale) { Locale.first || create(:locale, name: 'pt-BR') }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }

  it 'queues on zip_downloads' do
    expect(described_class.new.queue_name).to eq('zip_downloads')
  end

  it 'preserves the current live version when album still exists' do
    album = Album.new(
      site: site,
      user: user,
      publish: true,
      slug: 'album-cleanup-live',
      skip_photos_limit_validation: true,
      i18ns_attributes: [{ locale_id: locale.id, title: 'Album Cleanup Live' }]
    )
    album.save(validate: false)
    expected_version = Weby::AlbumZipService.new(album).version

    expect(Weby::AlbumZipService).to receive(:purge_caches_for).with(
      site_id: site.id,
      album_id: album.id,
      keep_version: expected_version
    ).and_return(1)

    described_class.perform_now(site.id, album.id)
  end

  it 'purges all cached ZIP versions when album no longer exists' do
    expect(Weby::AlbumZipService).to receive(:purge_caches_for).with(
      site_id: site.id,
      album_id: 999_999,
      keep_version: nil
    ).and_return(2)

    described_class.perform_now(site.id, 999_999)
  end
end
