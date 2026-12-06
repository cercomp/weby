require 'rails_helper'

describe Extension do
  it { expect(subject).to belong_to(:site) }

  it { expect(subject).to validate_presence_of(:name) }
  it { expect(subject).to validate_presence_of(:site) }

  describe '.import' do
    let(:locale) { create(:locale) }
    let(:site) { create(:site, locales: [locale]) }

    it 'creates extension on site association and skips duplicates by name' do
      expect do
        site.extensions.import('id' => 77, 'name' => 'journal', '@type' => 'Extension')
      end.to change(Extension, :count).by(1)

      created = site.extensions.last
      expect(created.id).not_to eq(77)
      expect(created.name).to eq('journal')

      expect do
        site.extensions.import('name' => 'journal')
      end.not_to change(Extension, :count)
    end

    it 'imports an array of extension hashes' do
      expect do
        site.extensions.import([
          { 'extension' => { 'name' => 'calendar' } },
          { 'name' => 'feedback' }
        ], site_id: site.id)
      end.to change(Extension, :count).by(2)
    end

    it 'allows importing an extension already installed on another site (DT-05)' do
      other_site = create(:site, locales: [locale])
      other_site.extensions.create!(name: 'journal')

      expect do
        site.extensions.import({ 'name' => 'journal' }, site_id: site.id)
      end.to change { site.extensions.count }.by(1)
    end
  end
end
