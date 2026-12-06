require 'rails_helper'

describe Component do
  it { expect(subject).to belong_to(:skin) }

  it { expect(subject).to validate_presence_of(:name) }
  it { expect(subject).to validate_presence_of(:place_holder) }

  it 'should publish default is true' do
    expect(subject.publish).to eql true
  end

  context 'before_save' do
    before do
      component = Component.new(publish: false)
      component.save
    end

    it { should_not be_valid }
  end

  describe 'after_destroy' do
    let(:locale) { create(:locale) }
    let(:site) { create(:site, locales: [locale]) }
    let(:skin) { create(:skin, site_id: site.id) }

    it 'destroys child components when delete_children is true' do
      group = create(:component, skin: skin, name: 'components_group', place_holder: 'home')
      child = create(:component, skin: skin, name: 'blank', place_holder: group.id.to_s)

      group.delete_children = true
      expect { group.destroy! }.to change(Component, :count).by(-2)
      expect(Component.find_by(id: child.id)).to be_nil
    end

    it 'moves child components to parent place_holder when delete_children is falsy' do
      group = create(:component, skin: skin, name: 'components_group', place_holder: 'home')
      child = create(:component, skin: skin, name: 'blank', place_holder: group.id.to_s)

      group.destroy!
      expect(child.reload.place_holder).to eq('home')
    end
  end

  describe '.import' do
    let(:locale) { create(:locale) }
    let(:site) { create(:site, locales: [locale]) }
    let(:skin) { create(:skin, site_id: site.id) }
    let(:import_context) do
      ctx = Weby::ImportContext.new
      ctx.register_menu(10, 99)
      ctx
    end

    it 'imports component, rewrites body upload paths, maps menu_id, persists JSON, and imports children' do
      expect do
        skin.components.import(
          {
            'id' => 50,
            'name' => 'components_group',
            'place_holder' => 'top',
            'settings' => { body: { 'pt-BR' => '<img src="/up/999/o/a.png">' }, menu_id: 10 }.to_s,
            'children' => [
              { 'name' => 'blank', 'place_holder' => '50', 'settings' => {}.to_s, 'children' => [] }
            ]
          },
          site_id: site.id,
          import_context: import_context
        )
      end.to change(Component, :count).by(2)

      imported_group = skin.components.find_by!(name: 'components_group')
      expect(Weby::SafeHashSerializer.json_object?(imported_group.settings)).to be(true)
      expect(imported_group.settings_map[:body]['pt-BR']).to include("/up/#{site.id}/o/a.png")
      expect(imported_group.settings_map[:menu_id]).to eq('99')

      imported_child = skin.components.find_by!(name: 'blank')
      expect(imported_child.place_holder).to eq(imported_group.id.to_s)
    end

    it 'blocks malicious RCE payloads in imported component settings without executing code' do
      expect do
        skin.components.import(
          {
            'name' => 'blank',
            'place_holder' => 'top',
            'settings' => 'system("echo pwned")',
            'children' => []
          },
          site_id: site.id,
          import_context: import_context
        )
      end.to raise_error(Weby::SafeHashSerializer::UnsafePayloadError)
    end
  end

  describe 'DT-01 safe serialization' do
    let(:locale) { create(:locale) }
    let(:site) { create(:site, locales: [locale]) }
    let(:skin) { create(:skin, site_id: site.id) }

    it 'reads legacy Ruby Hash settings and writes canonical JSON on save' do
      comp = skin.components.create!(name: 'blank', place_holder: 'top')
      comp.update_column(:settings, '{:menu_id=>"15", :body=>{"pt-BR"=>"Olá"}}')

      reloaded = Component.find(comp.id)
      expect(reloaded.settings_map[:menu_id]).to eq('15')
      expect(reloaded.settings_map[:body]['pt-BR']).to eq('Olá')

      reloaded.save!
      expect(Weby::SafeHashSerializer.json_object?(reloaded.reload.settings)).to be(true)
    end
  end
end
