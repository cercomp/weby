# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PurgeExpiredAlbumZipCachesJob, type: :job do
  it 'queues on zip_downloads' do
    expect(described_class.new.queue_name).to eq('zip_downloads')
  end

  it 'delegates expired cache cleanup to Weby::AlbumZipService.purge_expired_caches!' do
    stats = { scanned: 3, expired: 2, deleted: 2, errors: 0 }
    expect(Weby::AlbumZipService).to receive(:purge_expired_caches!).and_return(stats)

    expect(described_class.perform_now).to eq(stats)
  end
end
