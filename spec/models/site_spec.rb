require 'rails_helper'

describe Site do

  # context 'url' do
  #   it { expect(subject).to validate_presence_of(:url) }

  #   it 'should accept valid url formats' do
  #     expect(subject).to allow_value('http://www.ufg.br').for(:url)
  #     expect(subject).to allow_value('https://www.test.ufg.br').for(:url)
  #   end

  #   it 'should reject invalid url formats' do
  #     expect(subject).not_to allow_value('www.ufg.br').for(:url)
  #     expect(subject).not_to allow_value('random_string').for(:url)
  #   end
  # end

  context 'name' do
    it { expect(subject).to validate_presence_of(:name) }

    it 'should accept valid name formats' do
      expect(subject).to allow_value('myname300-_').for(:name)
    end

    it 'should reject invalid name formats' do
      expect(subject).not_to allow_value('@#This_should_not_pass').for(:name)
    end
  end

  context 'per_page' do
    it { expect(subject).to validate_presence_of(:per_page) }

    it 'should accept valid per_page formats' do
      expect(subject).to allow_value('10,15,20,25').for(:per_page)
    end

    it 'should reject invalid per_page formats' do
      expect(subject).not_to allow_value('none').for(:per_page)
    end
  end

  it { expect(subject).to validate_presence_of(:title) }
  it { expect(subject).to validate_length_of(:title).is_at_most(50) }

  it { expect(subject).to have_many(:subsites).class_name('Site').with_foreign_key('parent_id') }
  it { expect(subject).to belong_to(:main_site).class_name('Site').with_foreign_key('parent_id').optional }

  it { expect(subject).to have_many(:roles) }

  it { expect(subject).to have_many(:views) }

  it { expect(subject).to have_many(:menus).dependent(:destroy).order(:position) }
  it { expect(subject).to have_many(:menu_items).through(:menus) }

  it { expect(subject).to have_many(:pages).dependent(:destroy) }

  it { expect(subject).to have_many(:pages_i18ns).through(:pages) }

  # StickerBanners
  it { expect(subject).to have_many(:banners).through(:banner_sites).source(:banner) }
  it { expect(subject).to have_many(:own_banners).class_name('Sticker::Banner').dependent(:destroy) }

  it { expect(subject).to have_many(:styles) }
  it { expect(subject).to have_many(:skins) }

  it { expect(subject).to belong_to(:repository).with_foreign_key('top_banner_id').optional }

  it { expect(subject).to have_many(:repositories) }

  it { expect(subject).to have_many(:extensions) }

  it { expect(subject).to have_and_belong_to_many(:locales) }

  it { expect(subject).to have_and_belong_to_many(:groupings) }

  describe 'Scopes' do
    let!(:locale) { create(:locale) }

    it '.name_or_description_like matches name, description, or title' do
      subject = create(:site, name: 'subject', title: 'Subj', description: 'Description', locales: [locale])
      site = create(:site, name: 'site', title: 'Portal', description: 'Here', locales: [locale])

      expect(Site.name_or_description_like('ect')).to include(subject)
      expect(Site.name_or_description_like('ite')).not_to include(subject)
      expect(Site.name_or_description_like('Here')).to include(site)
      expect(Site.name_or_description_like('ption')).not_to include(site)
    end

    it '.active returns only active sites and .name_equal matches case-insensitively' do
      active_site = create(:site, name: 'portal-ativo', status: 'active', locales: [locale])
      inactive_site = create(:site, name: 'portal-inativo', status: 'inactive', locales: [locale])

      expect(Site.active).to include(active_site)
      expect(Site.active).not_to include(inactive_site)
      expect(Site.name_equal('PORTAL-ATIVO')).to contain_exactly(active_site)
    end

    it '.visible excludes sites linked only to hidden groupings' do
      visible_site = create(:site, name: 'visivel', locales: [locale])
      hidden_site = create(:site, name: 'oculto', locales: [locale])
      hidden_group = create(:grouping, hidden: true)
      hidden_site.groupings << hidden_group

      expect(Site.visible).to include(visible_site)
      expect(Site.visible).not_to include(hidden_site)
    end
  end
end
