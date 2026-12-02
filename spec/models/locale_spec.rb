require 'rails_helper'

describe Locale do
  it { expect(subject).to have_and_belong_to_many(:sites) }
  it { expect(subject).to have_many(:news).class_name('Page::I18ns')  }

  describe '.import' do
    it 'imports a single locale hash stripping protected attributes' do
      expect do
        Locale.import('id' => 999, 'site_id' => 10, 'type' => 'Locale', 'name' => 'pt-BR', 'flag' => 'br.png')
      end.to change(Locale, :count).by(1)

      imported = Locale.last
      expect(imported.id).not_to eq(999)
      expect(imported.name).to eq('pt-BR')
    end

    it 'imports an array of locale hashes and nested locales key' do
      expect do
        Locale.import([
          { 'locales' => { 'name' => 'en', 'flag' => 'us.png' } },
          { 'name' => 'es', 'flag' => 'es.png' }
        ])
      end.to change(Locale, :count).by(2)

      expect(Locale.pluck(:name)).to include('en', 'es')
    end
  end
end
