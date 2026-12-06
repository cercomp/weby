# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Skin, type: :model do
  let(:locale) { create(:locale) }
  let(:site) { create(:site, locales: [locale]) }
  let(:skin) { create(:skin, site: site) }

  describe 'DT-01 safe variables serialization' do
    it 'reads legacy Ruby Hash variables and writes canonical JSON on set_variable' do
      skin.update_column(:variables, '{"primary_color"=>"blue"}')
      reloaded = Skin.find(skin.id)

      expect(reloaded.get_variable('primary_color')).to eq('blue')

      reloaded.set_variable('secondary_color', 'green')
      reloaded.save!

      expect(Weby::SafeHashSerializer.json_object?(reloaded.reload.variables)).to be(true)
      expect(reloaded.get_variable('secondary_color')).to eq('green')
    end

    it 'adds and removes custom colors using JSON serialization without eval' do
      skin.add_custom_color('primary_color', '#123456', 'my_custom')
      expect(Weby::SafeHashSerializer.json_object?(skin.reload.variables)).to be(true)
      expect(skin.get_custom_colors('primary_color')).to have_key('my_custom')

      skin.remove_custom_color('primary_color', 'my_custom')
      expect(skin.reload.get_custom_colors('primary_color')).not_to have_key('my_custom')
    end

    it 'rejects malicious payloads in variables without executing code' do
      skin.update_column(:variables, 'system("id")')
      expect { skin.reload.get_variable('primary_color') }.to raise_error(Weby::SafeHashSerializer::UnsafePayloadError)
    end
  end
end
