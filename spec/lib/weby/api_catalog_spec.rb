# frozen_string_literal: true

require 'weby/api_catalog'

RSpec.describe Weby::APICatalog do
  describe '.all' do
    it 'contains unique endpoint ids across all categories' do
      ids = described_class.all.map { |e| e[:id] }
      expect(ids).not_to be_empty
      expect(ids.uniq.size).to eq(ids.size)
    end

    it 'includes REST v1, Swagger, URL shortener, uploads and internal engine routes' do
      paths = described_class.all.map { |e| e[:path] }
      expect(paths).to include(
        '/api-docs',
        '/api-docs/v1/swagger.yaml',
        '/api/v1/sites',
        '/api/v1/:site_id/pages',
        '/api/v1/:site_id/news',
        '/api/v1/:site_id/events',
        '/api/v1/:site_id/banners',
        '/api/v1/:site_id/menus',
        '/api/v1/users/find',
        '/r/shorten',
        '/r/:code',
        '/admin/uploads/presign',
        '/banners',
        '/feed',
        '/calendar'
      )
    end
  end

  describe '.filter' do
    it 'filters by category' do
      results = described_class.filter(category: 'Encurtador de URLs')
      expect(results).not_to be_empty
      expect(results.map { |e| e[:category] }.uniq).to eq(['Encurtador de URLs'])
    end

    it 'filters by HTTP method' do
      results = described_class.filter(method: 'DELETE')
      expect(results.map { |e| e[:path] }).to include('/api/v1/sites/:id')
    end

    it 'filters by search term across path and description' do
      results = described_class.filter(search: 'shorten')
      expect(results.map { |e| e[:path] }).to include('/r/shorten')
    end

    it 'filters by scope and auth' do
      results = described_class.filter(scope: 'Global', auth: 'App Token')
      expect(results).not_to be_empty
      expect(results).to all(include(scope: 'Global', auth: 'App Token'))
    end
  end

  describe '.to_csv' do
    it 'exports endpoints with header row and expected fields' do
      subset = described_class.filter(category: 'Documentação')
      csv = described_class.to_csv(subset)
      rows = CSV.parse(csv, headers: true)

      expect(rows.headers).to include('id', 'name', 'category', 'method', 'path', 'scope', 'auth', 'format', 'controller', 'description', 'status')
      expect(rows.size).to eq(subset.size)
      expect(rows.map { |r| r['path'] }).to include('/api-docs', '/api-docs/v1/swagger.yaml')
    end
  end

  describe '.to_json_payload' do
    it 'returns metadata and the requested endpoints list' do
      subset = described_class.filter(category: 'Documentação')
      payload = described_class.to_json_payload(subset)

      expect(payload[:total]).to eq(subset.size)
      expect(payload[:generated_at]).to match(/\A\d{4}-\d{2}-\d{2}T/)
      expect(payload[:endpoints]).to eq(subset)
    end
  end
end
