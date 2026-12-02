require 'rails_helper'

describe Setting do
  it { expect(subject).to validate_uniqueness_of(:name) }
  it { expect(subject).to validate_presence_of(:name) }
  it { expect(subject).to validate_presence_of(:value) }

  describe '#check_value' do
    it 'validates inclusion for array-based settings such as login_protocol and maintenance_mode' do
      expect(Setting.new(name: 'login_protocol', value: 'https')).to be_valid
      expect(Setting.new(name: 'login_protocol', value: 'ftp')).not_to be_valid

      expect(Setting.new(name: 'maintenance_mode', value: 'true')).to be_valid
      expect(Setting.new(name: 'maintenance_mode', value: 'invalid')).not_to be_valid
    end

    it 'validates numericality for numeric settings' do
      expect(Setting.new(name: 'per_page_default', value: '15')).to be_valid
      expect(Setting.new(name: 'per_page_default', value: 'abc')).not_to be_valid
    end

    it 'accepts text settings and unpatterned setting names' do
      expect(Setting.new(name: 'accessibility_text', value: 'Texto livre')).to be_valid
      expect(Setting.new(name: 'custom_setting', value: 'qualquer')).to be_valid
    end
  end
end
