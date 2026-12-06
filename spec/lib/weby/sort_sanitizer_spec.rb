# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Weby::SortSanitizer do
  let(:allowed) { %w[pages.id pages.created_at pages.view_count] }

  describe '.sanitize' do
    it 'allows whitelisted column and valid directions (case-insensitive)' do
      sql = described_class.sanitize('pages.view_count', 'ASC', allowed: allowed, default_column: 'pages.created_at')
      expect(sql).to be_a(Arel::Nodes::SqlLiteral)
      expect(sql.to_s).to eq('pages.view_count asc')
    end

    it 'falls back to default column and direction when inputs are nil or blank' do
      sql = described_class.sanitize(nil, '', allowed: allowed, default_column: 'pages.created_at', default_direction: 'desc')
      expect(sql.to_s).to eq('pages.created_at desc')
    end

    it 'rejects SQL injection payloads and falls back safely' do
      sql = described_class.sanitize(
        '(SELECT pg_sleep(5))',
        'desc; DROP TABLE users--',
        allowed: allowed,
        default_column: 'pages.created_at',
        default_direction: 'desc'
      )
      expect(sql.to_s).to eq('pages.created_at desc')
    end
  end
end
