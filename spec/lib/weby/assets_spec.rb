require 'rails_helper'

RSpec.describe Weby::Assets do
  describe '.asset_host_for' do
    around do |example|
      keys = %w[STORAGE_HOST STORAGE_BUCKET STORAGE_HOST_ALBUM STORAGE_BUCKET_ALBUM ASSETS_LOCAL]
      backup = keys.each_with_object({}) { |k, h| h[k] = ENV[k] }
      example.run
    ensure
      backup.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
    end

    before do
      ENV['STORAGE_HOST'] = 'files.example.test'
      ENV['STORAGE_BUCKET'] = 'weby-prod'
      ENV['STORAGE_HOST_ALBUM'] = 'albums.example.test'
      ENV['STORAGE_BUCKET_ALBUM'] = 'weby-albums'
    end

    it 'routes both assets and uploads to storage when ASSETS_LOCAL is not true' do
      ENV.delete('ASSETS_LOCAL')

      expect(described_class.asset_host_for('/assets/application-123.js', nil)).to eq('//files.example.test/weby-prod')
      expect(described_class.asset_host_for('/up/10/o/doc.pdf', nil)).to eq('//files.example.test/weby-prod')
      expect(described_class.asset_host_for('/up/10/albums/5/photo.jpg', nil)).to eq('//albums.example.test/weby-albums')
    end

    it 'serves /assets locally while keeping /up uploads on storage when ASSETS_LOCAL=true' do
      ENV['ASSETS_LOCAL'] = 'true'

      expect(described_class.asset_host_for('/assets/application-123.js', nil)).to be_nil
      expect(described_class.asset_host_for('/up/10/o/doc.pdf', nil)).to eq('//files.example.test/weby-prod')
      expect(described_class.asset_host_for('/up/10/albums/5/photo.jpg', nil)).to eq('//albums.example.test/weby-albums')
    end
  end
end
