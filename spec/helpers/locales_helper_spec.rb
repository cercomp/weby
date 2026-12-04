require 'rails_helper'

RSpec.describe LocalesHelper, type: :helper do
  describe '#flag' do
    it 'renders SVG image tag for mapped locales' do
      locale = Locale.new(name: 'pt-BR')
      html = helper.flag(locale)
      expect(html).to include('/assets/flags/brasil')
      expect(html).to include('<img')
    end

    it 'renders safe text fallback when locale SVG is missing' do
      locale = Locale.new(name: 'xx-UNKNOWN')
      expect { helper.flag(locale) }.not_to raise_error
      html = helper.flag(locale)
      expect(html).to include('lang-name')
      expect(html).not_to include('<img')
    end

    it 'returns empty safe string when locale is nil' do
      expect(helper.flag(nil)).to eq('')
    end
  end
end
