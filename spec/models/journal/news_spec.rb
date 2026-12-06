# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Journal::News, type: :model do
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }

  describe '.get_news_db (DT-03)' do
    it 'orders by whitelisted column and direction' do
      relation = described_class.get_news_db(site, sort_column: 'journal_news.view_count', sort_direction: 'asc', page: 1, per_page: 10)
      expect(relation.to_sql).to include('journal_news.view_count asc')
    end

    it 'sanitizes SQL injection and blank sort inputs to safe defaults' do
      relation = described_class.get_news_db(
        site,
        sort_column: '(SELECT pg_sleep(5))',
        sort_direction: 'desc; DROP TABLE users--',
        page: 1,
        per_page: 10
      )
      expect(relation.to_sql).to include('journal_news.created_at desc')
      expect(relation.to_sql).not_to include('pg_sleep')
      expect(relation.to_sql).not_to include('DROP TABLE')
    end
  end
end
