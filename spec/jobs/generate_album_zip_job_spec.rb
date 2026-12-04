require 'rails_helper'

RSpec.describe GenerateAlbumZipJob, type: :job do
  let(:locale) { Locale.first || create(:locale, name: 'pt-BR') }
  let(:site) { create(:site, locales: [locale]) }
  let(:user) { create(:user) }

  it 'queues on zip_downloads' do
    expect(described_class.new.queue_name).to eq('zip_downloads')
  end

  it 'delegates build_zip_for! to Weby::AlbumZipService' do
    album = Album.new(
      site: site,
      user: user,
      publish: true,
      slug: 'album-job',
      skip_photos_limit_validation: true,
      i18ns_attributes: [{ locale_id: locale.id, title: 'Album Job' }]
    )
    album.save(validate: false)

    service = instance_double(Weby::AlbumZipService, build_zip_for!: true)
    allow(Weby::AlbumZipService).to receive(:new).with(album).and_return(service)

    described_class.perform_now(album.id, '1_0_0')

    expect(service).to have_received(:build_zip_for!).with('1_0_0')
  end

  it 'returns nil safely when album does not exist' do
    expect { described_class.perform_now(-1) }.not_to raise_error
  end
end
