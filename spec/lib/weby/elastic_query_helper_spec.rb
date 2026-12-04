require 'rails_helper'

RSpec.describe Weby::ElasticQueryHelper do
  describe '.search_locale' do
    it 'maps supported locales and falls back to ptbr for unsupported ones' do
      I18n.with_locale('en') { expect(described_class.search_locale).to eq('en') }
      I18n.with_locale('zh-CN') { expect(described_class.search_locale).to eq('ptbr') }
    end
  end

  describe '.sort_clause' do
    let(:permitted) { { 'pages.id': 'id', 'pages.created_at': 'created_at' } }

    it 'adds unmapped_type long for id sort and normalizes direction' do
      clause = described_class.sort_clause({ sort: 'pages.id', sort_direction: 'INVALID' }, permitted)
      expect(clause).to eq([{ 'id' => { order: 'desc', unmapped_type: 'long' } }])
    end

    it 'returns nil for unpermitted sort columns' do
      expect(described_class.sort_clause({ sort: 'pages.evil', sort_direction: 'asc' }, permitted)).to be_nil
    end
  end

  describe '.execute_search' do
    it 'retries without sort when Searchkick raises InvalidQueryError' do
      fake_model = double('SearchModel', name: 'Page')
      calls = []
      allow(fake_model).to receive(:search) do |opts|
        calls << opts
        raise Searchkick::InvalidQueryError, 'Fielddata access on the _id field is disallowed' if calls.size == 1

        :ok
      end

      res = described_class.execute_search(fake_model, { body: { query: {}, sort: [{ '_id' => 'desc' }] }, page: 1 })
      expect(res).to eq(:ok)
      expect(calls.size).to eq(2)
      expect(calls[1][:body]).not_to have_key(:sort)
    end
  end
end
