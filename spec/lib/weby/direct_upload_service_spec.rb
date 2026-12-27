require 'spec_helper'
require 'active_support/all'
require File.expand_path('../../../lib/weby/direct_upload_service', __dir__)

RSpec.describe Weby::DirectUploadService do
  describe '.validate_metadata!' do
    it 'accepts valid image metadata and sanitizes filename' do
      clean = described_class.validate_metadata!(
        filename: '../../Minha Foto (1).png',
        content_type: 'image/png',
        byte_size: 1024,
        upload_scope: :repository,
        max_bytes: 5.megabytes
      )
      expect(clean).to eq('Minha_Foto__1_.png')
    end

    it 'rejects dangerous extensions and disallowed MIME types' do
      expect do
        described_class.validate_metadata!(
          filename: 'shell.php',
          content_type: 'application/pdf',
          byte_size: 100,
          max_bytes: 5.megabytes
        )
      end.to raise_error(described_class::ValidationError, /Extensão/)

      expect do
        described_class.validate_metadata!(
          filename: 'foto.png',
          content_type: 'text/html',
          byte_size: 100,
          max_bytes: 5.megabytes
        )
      end.to raise_error(described_class::ValidationError, /Tipo/)
    end

    it 'rejects zero-byte or oversized files' do
      expect do
        described_class.validate_metadata!(
          filename: 'empty.pdf',
          content_type: 'application/pdf',
          byte_size: 0,
          max_bytes: 5.megabytes
        )
      end.to raise_error(described_class::ValidationError, /Tamanho/)

      expect do
        described_class.validate_metadata!(
          filename: 'huge.pdf',
          content_type: 'application/pdf',
          byte_size: 6.megabytes,
          max_bytes: 5.megabytes
        )
      end.to raise_error(described_class::ValidationError, /limite máximo/)
    end
  end

  describe '.presign' do
    it 'returns fallback_form cleanly when S3 is not configured' do
      result = described_class.presign(
        site_id: 2,
        filename: 'doc.pdf',
        content_type: 'application/pdf',
        byte_size: 2048,
        max_bytes: 5.megabytes
      )
      expect(result[:mode]).to eq('fallback_form')
      expect(result[:reason]).to eq('s3_not_configured')
    end

    it 'returns presigned PUT payload when S3 bucket is available' do
      fake_obj = double('s3_object')
      fake_bucket = double('s3_bucket', object: fake_obj)
      expect(fake_obj).to receive(:presigned_url).with(
        :put,
        hash_including(expires_in: described_class::PRESIGN_EXPIRES_IN, content_type: 'image/jpeg')
      ).and_return('https://s3.example.local/bucket/tmp/uploads/2/album/uuid/foto.jpg?sig=abc')

      result = described_class.presign(
        site_id: 2,
        filename: 'foto.jpg',
        content_type: 'image/jpeg',
        byte_size: 6.megabytes,
        upload_scope: :album,
        max_bytes: 20.megabytes,
        bucket: fake_bucket
      )

      expect(result[:mode]).to eq('s3_direct')
      expect(result[:method]).to eq('PUT')
      expect(result[:key]).to start_with('tmp/uploads/2/album/')
      expect(result[:multipart_recommended]).to be(true)
    end
  end

  describe '.verify_uploaded_object' do
    it 'blocks cross-site keys and path traversal' do
      expect do
        described_class.verify_uploaded_object(site_id: 2, key: 'tmp/uploads/99/repository/uuid/file.pdf')
      end.to raise_error(described_class::ValidationError, /inválida/)

      expect do
        described_class.verify_uploaded_object(site_id: 2, key: 'tmp/uploads/2/../99/file.pdf')
      end.to raise_error(described_class::ValidationError, /inválida/)
    end

    it 'verifies uploaded S3 object via HEAD' do
      head = double('head', content_length: 4096, content_type: 'image/png', etag: '"abc123"')
      fake_obj = double('s3_object', head: head)
      fake_bucket = double('s3_bucket', object: fake_obj)

      info = described_class.verify_uploaded_object(
        site_id: 2,
        key: 'tmp/uploads/2/repository/uuid/logo.png',
        max_bytes: 10.megabytes,
        bucket: fake_bucket
      )
      expect(info).to eq(
        key: 'tmp/uploads/2/repository/uuid/logo.png',
        byte_size: 4096,
        content_type: 'image/png',
        etag: 'abc123'
      )
    end
  end

  describe '.cors_policy' do
    it 'builds minimal CORS rules exposing ETag' do
      policy = described_class.cors_policy(allowed_origins: ['https://*.ufg.br'])
      rule = policy[:CORSRules].first
      expect(rule[:AllowedOrigins]).to eq(['https://*.ufg.br'])
      expect(rule[:AllowedMethods]).to eq(%w[PUT GET HEAD])
      expect(rule[:ExposeHeaders]).to eq(%w[ETag])
    end
  end

  describe 'routes and accessible dropzone integration' do
    let(:repo_root) { File.expand_path('../../..', __dir__) }

    it 'exposes POST presign and complete routes' do
      routes = File.read(File.join(repo_root, 'config/routes.rb'))
      expect(routes).to include('resources :uploads, only: []')
      expect(routes).to include('post :presign')
      expect(routes).to include('post :complete')
    end

    it 'adds accessible dropzone markup to repositories/new and albums/_photos' do
      repo_view = File.read(File.join(repo_root, 'app/views/sites/admin/repositories/new.html.erb'))
      album_view = File.read(File.join(repo_root, 'app/views/sites/admin/albums/_photos.html.erb'))
      expect(repo_view).to include('data-weby-dropzone="true"')
      expect(repo_view).to include('aria-live="polite"')
      expect(album_view).to include('data-weby-dropzone="true"')
      expect(album_view).to include('weby_uploader')
    end
  end
end
