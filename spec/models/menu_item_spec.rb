require 'rails_helper'

describe MenuItem do
  it { expect(subject).to belong_to(:menu) }
  it { expect(subject).to validate_presence_of(:menu_id) }

  it { expect(subject).to belong_to(:parent).class_name('MenuItem').optional }

  it { expect(subject).to have_many(:children).dependent(:destroy) }
  it { expect(subject).to have_many(:children).class_name('MenuItem') }
  it { expect(subject).to have_many(:children).with_foreign_key('parent_id') }

  it { expect(subject).to validate_numericality_of(:position) }

  context 'html_class' do
    it 'should accept valid name for html class' do
      expect(subject).to allow_value('classe001_-').for(:html_class)
    end
  end

  describe 'after_save' do
    it 'propagates publish status to children when publish changes' do
      locale = create(:locale)
      site = create(:site, locales: [locale])
      menu = create(:menu, site: site)
      parent = create(:menu_item, menu: menu, publish: true)
      child = create(:menu_item, menu: menu, parent: parent, publish: true)

      parent.update!(publish: false)
      expect(child.reload.publish).to eq(false)
    end
  end

  describe '#update_positions' do
    it 'reorders items and updates parent_id from serialized hierarchy' do
      locale = create(:locale)
      site = create(:site, locales: [locale])
      menu = create(:menu, site: site)
      item1 = create(:menu_item, menu: menu, position: 1)
      item2 = create(:menu_item, menu: menu, position: 2)

      item2.update_positions({ item2.id.to_s => item1.id.to_s, item1.id.to_s => 'root' })

      expect(item2.reload.parent_id).to eq(item1.id)
      expect(item2.position).to eq(1)
    end
  end

  describe '.import' do
    it 'imports menu items recursively, keeps http(s) URLs, and strips relative URLs' do
      locale = create(:locale)
      site = create(:site, locales: [locale])
      menu = create(:menu, site: site)

      expect do
        menu.menu_items.import(
          'url' => '/internal/page',
          'position' => 1,
          'publish' => true,
          'html_class' => 'root_cls',
          'i18ns' => [{ 'locale_id' => locale.id, 'title' => 'Root', 'description' => '' }],
          'children' => [
            {
              'url' => 'https://cercomp.ufg.br',
              'position' => 1,
              'publish' => true,
              'html_class' => 'child_cls',
              'i18ns' => [{ 'locale_id' => locale.id, 'title' => 'Child', 'description' => '' }],
              'children' => []
            }
          ]
        )
      end.to change(MenuItem, :count).by(2)

      root = menu.root_menu_items.first
      expect(root.url).to be_nil
      expect(root.children.first.url).to eq('https://cercomp.ufg.br')
    end
  end

  describe 'cycle validation' do
    let(:locale) { Locale.first || create(:locale, name: 'pt-BR') }
    let(:site) { create(:site, locales: [locale]) }
    let(:menu) { create(:menu, site: site) }

    it 'rejects self-referencing parent_id' do
      item = create(:menu_item, menu: menu)
      item.parent_id = item.id
      expect(item).not_to be_valid
      expect(item.errors[:parent_id]).to be_present
    end

    it 'rejects indirect parent_id cycle (A -> B -> A)' do
      parent = create(:menu_item, menu: menu)
      child = create(:menu_item, menu: menu, parent: parent)

      parent.parent_id = child.id
      expect(parent).not_to be_valid
      expect(parent.errors[:parent_id]).to be_present
    end
  end
end
