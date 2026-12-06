require 'rails_helper'

describe Menu do
  it { expect(subject).to validate_presence_of(:name) }
  it { expect(subject).to validate_presence_of(:site) }

  it { expect(subject).to belong_to(:site) }

  it { expect(subject).to have_many(:menu_items).dependent(:destroy) }
  it { expect(subject).to have_many(:root_menu_items).class_name('MenuItem') }

  context '#items_by_parent' do
    before do
      @item1 = double(:item1, parent_id: 1, published: true)
      @item2 = double(:item2, parent_id: 2, published: true)
      @item3 = double(:item3, parent_id: 3, published: false)
      @items_published = double(published: [@item1, @item2])
      @items = double(menu_items: [@item1, @item2, @item3])
    end

    it 'returns menu items published grouped by parent_id' do
      allow(subject).to receive(:menu_items).and_return @items
      allow(@items).to receive(:published).and_return @items_published.published

      expect(subject.items_by_parent(true)).to eq(1 => [@item1], 2 => [@item2])
    end

    it 'returns all menu items grouped by parent_id' do
      allow(subject).to receive(:menu_items).and_return @items.menu_items

      expect(subject.items_by_parent(false)).to eq(1 => [@item1], 2 => [@item2], 3 => [@item3])
    end

    it 'handles models deserialized from cache with nil strict_loading_mode' do
      locale = create(:locale)
      site = create(:site, locales: [locale])
      menu = create(:menu, site: site)
      menu.instance_variable_set(:@strict_loading_mode, nil)

      expect { menu.items_by_parent(true) }.not_to raise_error
    end
  end

  describe '.import' do
    let(:locale) { create(:locale) }
    let(:site) { create(:site, locales: [locale]) }
    let(:import_context) { Weby::ImportContext.new }

    it 'imports a menu, stores ID mapping in ImportContext, and imports root menu items' do
      expect do
        site.menus.import(
          {
            'menu' => {
              'id' => 42,
              'name' => 'Principal',
              'root_menu_items' => [
                {
                  'url' => 'https://ufg.br',
                  'position' => 1,
                  'publish' => true,
                  'html_class' => 'nav-link',
                  'i18ns' => [{ 'locale_id' => locale.id, 'title' => 'Portal', 'description' => 'Desc' }],
                  'children' => []
                }
              ]
            }
          },
          import_context: import_context
        )
      end.to change(Menu, :count).by(1).and change(MenuItem, :count).by(1)

      imported_menu = site.menus.last
      expect(imported_menu.name).to eq('Principal')
      expect(import_context.resolve_menu('42')).to eq(imported_menu.id.to_s)
      expect(imported_menu.menu_items.first.url).to eq('https://ufg.br')
    end
  end
end
