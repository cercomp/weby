# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Album, type: :model do
  let(:locale) { Locale.first || create(:locale, name: 'pt-BR') }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }

  def create_album
    a = Album.new(
      site: site,
      user: user,
      publish: true,
      slug: "album-cb-#{rand(1000..9999)}",
      skip_photos_limit_validation: true,
      i18ns_attributes: [{ locale_id: locale.id, title: 'Album Callback' }]
    )
    a.save(validate: false)
    a
  end

  describe 'ZIP cache cleanup callbacks' do
    before do
      ActiveJob::Base.queue_adapter.enqueued_jobs.clear
    end

    it 'enqueues delayed CleanupAlbumZipCacheJob when album is updated' do
      album = create_album
      ActiveJob::Base.queue_adapter.enqueued_jobs.clear

      album.assign_attributes(publish: false)
      album.save(validate: false)

      jobs = ActiveJob::Base.queue_adapter.enqueued_jobs.select { |j| j[:job] == CleanupAlbumZipCacheJob }
      expect(jobs.size).to eq(1)
      expect(jobs.first[:args]).to eq([site.id, album.id])
      expect(jobs.first[:at]).to be_present
    end

    it 'enqueues immediate CleanupAlbumZipCacheJob when album is destroyed' do
      album = create_album
      ActiveJob::Base.queue_adapter.enqueued_jobs.clear

      album.destroy!

      jobs = ActiveJob::Base.queue_adapter.enqueued_jobs.select { |j| j[:job] == CleanupAlbumZipCacheJob }
      expect(jobs.size).to eq(1)
      expect(jobs.first[:args]).to eq([site.id, album.id])
      expect(jobs.first[:at]).to be_nil
    end
  end
end
