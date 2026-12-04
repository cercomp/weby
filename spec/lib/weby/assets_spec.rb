require 'rails_helper'

RSpec.describe Weby::Assets do
  describe '.asset_host_for' do
    around do |example|
      keys = %w[
        STORAGE_HOST STORAGE_BUCKET
        STORAGE_HOST_ALBUM STORAGE_BUCKET_ALBUM
        STORAGE_HOST_ASSETS STORAGE_BUCKET_ASSETS
        ASSETS_LOCAL
      ]
      backup = keys.each_with_object({}) { |k, h| h[k] = ENV[k] }
      keys.each { |k| ENV.delete(k) }
      example.run
    ensure
      backup.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
    end

    before do
      ENV['STORAGE_HOST'] = 's3.example.ufg.br'
      ENV['STORAGE_BUCKET'] = 'weby'
      ENV['STORAGE_HOST_ALBUM'] = 's3-album.example.ufg.br'
      ENV['STORAGE_BUCKET_ALBUM'] = 'weby-album'
    end

    it 'uses production bucket for assets, uploads, and album bucket for albums by default' do
      expect(described_class.asset_host_for('/assets/application-123.css', nil)).to eq('//s3.example.ufg.br/weby')
      expect(described_class.asset_host_for('/up/10/o/doc.pdf', nil)).to eq('//s3.example.ufg.br/weby')
      expect(described_class.asset_host_for('/up/10/albums/5/f/foto.jpg', nil)).to eq('//s3-album.example.ufg.br/weby-album')
    end

    it 'serves assets locally when ASSETS_LOCAL=true while keeping uploads and albums on production S3' do
      ENV['ASSETS_LOCAL'] = 'true'

      expect(described_class.asset_host_for('/assets/application-123.css', nil)).to be_nil
      expect(described_class.asset_host_for('/up/10/o/doc.pdf', nil)).to eq('//s3.example.ufg.br/weby')
      expect(described_class.asset_host_for('/up/10/albums/5/f/foto.jpg', nil)).to eq('//s3-album.example.ufg.br/weby-album')
    end

    it 'routes assets to dedicated STORAGE_BUCKET_ASSETS while preserving production uploads and albums' do
      ENV['STORAGE_BUCKET_ASSETS'] = 'weby-homolog-assets'

      expect(described_class.asset_host_for('/assets/application-123.css', nil)).to eq('//s3.example.ufg.br/weby-homolog-assets')
      expect(described_class.asset_host_for('/up/10/o/doc.pdf', nil)).to eq('//s3.example.ufg.br/weby')
      expect(described_class.asset_host_for('/up/10/albums/5/f/foto.jpg', nil)).to eq('//s3-album.example.ufg.br/weby-album')
    end

    it 'supports AWS host formatting cleanly' do
      ENV['STORAGE_HOST'] = 's3-sa-east-1.amazonaws.com'
      ENV['STORAGE_HOST_ASSETS'] = 's3.amazonaws.com'
      ENV['STORAGE_BUCKET_ASSETS'] = 'weby-homolog-assets'

      expect(described_class.asset_host_for('/assets/app.js', nil)).to eq('//weby-homolog-assets.s3.amazonaws.com')
      expect(described_class.asset_host_for('/up/10/o/doc.pdf', nil)).to eq('//weby.s3-sa-east-1.amazonaws.com')
    end
  end
end
