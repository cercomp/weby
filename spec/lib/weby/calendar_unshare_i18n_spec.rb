require 'spec_helper'
require 'i18n'

RSpec.describe 'Calendar share/unshare I18n translations' do
  let(:backend) do
    b = I18n::Backend::Simple.new
    paths = Dir[File.expand_path('../../../vendor/engines/calendar/config/locales/**/*.yml', __dir__)] +
            Dir[File.expand_path('../../../config/locales/views/admin/activity_records/*.yml', __dir__)] +
            Dir[File.expand_path('../../../config/locales/views/sites/admin/activity_records/*.yml', __dir__)]
    b.load_translations(*paths)
    b
  end

  def translate(locale, key)
    backend.translate(locale, key)
  end

  it 'translates calendar.admin.events.unshare.unshared_event in pt-BR and en' do
    expect(translate(:'pt-BR', 'calendar.admin.events.unshare.unshared_event')).to eq('Compartilhamento removido com sucesso')
    expect(translate(:en, 'calendar.admin.events.unshare.unshared_event')).to eq('Shared event removed successfully')
  end

  it 'translates calendar.admin.events.share keys in pt-BR and en' do
    %w[successfully_shared cannot_share_shared_event share_failed].each do |key|
      expect(translate(:'pt-BR', "calendar.admin.events.share.#{key}")).to be_a(String).and satisfy { |s| !s.strip.empty? }
      expect(translate(:en, "calendar.admin.events.share.#{key}")).to be_a(String).and satisfy { |s| !s.strip.empty? }
    end
  end

  it 'translates shared_event and unshared_event in admin and site activity_records' do
    %w[
      admin.activity_records.list.shared_event
      admin.activity_records.list.unshared_event
      sites.admin.activity_records.list.shared_event
      sites.admin.activity_records.list.unshared_event
    ].each do |key|
      expect(translate(:'pt-BR', key)).to be_a(String).and satisfy { |s| !s.strip.empty? }
      expect(translate(:en, key)).to be_a(String).and satisfy { |s| !s.strip.empty? }
    end
  end
end
