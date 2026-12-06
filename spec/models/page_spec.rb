require 'rails_helper'

describe Page do
  it { expect(subject).to belong_to(:site) }
  it { expect(subject).to belong_to(:user).class_name('User') }

  it { expect(subject).to have_many(:views) }
  it { expect(subject).to have_many(:menu_items).dependent(:nullify) }
  it { expect(subject).to have_many(:posts_repositories).dependent(:destroy) }
  it { expect(subject).to have_many(:related_files).through(:posts_repositories) }

  it { expect(subject).to validate_presence_of(:user_id) }
  it { expect(subject).to validate_presence_of(:site_id) }

  describe 'scopes' do
    let(:locale) { create(:locale) }
    let(:site) { create(:site, locales: [locale]) }
    let(:user) { create(:user) }
    let(:other_user) { create(:user) }

    it '.published returns only published pages' do
      published_page = create(:page, site: site, user: user, publish: true)
      draft_page = create(:page, site: site, user: user, publish: false)

      expect(Page.published).to include(published_page)
      expect(Page.published).not_to include(draft_page)
    end

    it '.by_user filters pages by author' do
      user_page = create(:page, site: site, user: user)
      other_page = create(:page, site: site, user: other_user)

      expect(Page.by_user(user.id)).to include(user_page)
      expect(Page.by_user(user.id)).not_to include(other_page)
    end

    it '.with_search supports exact (0), AND (1), and OR (2) search modes' do
      p1 = create(:page, site: site, user: user, i18ns_attributes: [{ locale_id: locale.id, title: 'Portal Institucional', text: 'UFG Goiania' }])
      p2 = create(:page, site: site, user: user, i18ns_attributes: [{ locale_id: locale.id, title: 'Portal Noticias', text: 'Outro texto' }])

      expect(Page.with_search('Portal Institucional', 0)).to contain_exactly(p1)
      expect(Page.with_search('Portal Institucional', 1)).to contain_exactly(p1)
      expect(Page.with_search('Institucional Noticias', 2)).to include(p1, p2)
    end
  end

  describe '#to_param' do
    it "parameterizes the string 'id title'" do
      allow(subject).to receive(:id).and_return 1
      allow(subject).to receive(:title).and_return 'Titulo'

      expect(subject.to_param).to eq('1-titulo')
    end
  end

  describe '#real_updated_at' do
    it 'returns the most recent timestamp between page and its i18ns' do
      locale = create(:locale)
      site = create(:site, locales: [locale])
      user = create(:user)
      page = create(:page, site: site, user: user)

      future = 2.days.from_now
      page.i18ns.first.update_column(:updated_at, future)

      expect(page.reload.real_updated_at).to be_within(1.second).of(future)
    end
  end

  describe '.new_or_clone' do
    it 'clones publish state and i18ns attributes from existing page when id matches' do
      locale = create(:locale)
      site = create(:site, locales: [locale])
      user = create(:user)
      original = create(:page, site: site, user: user, publish: true, i18ns_attributes: [{ locale_id: locale.id, title: 'Original', text: 'Corpo' }])

      cloned = site.pages.new_or_clone(original.id)
      expect(cloned).to be_new_record
      expect(cloned.publish).to eq(true)
      expect(cloned.i18ns.first.title).to eq('Original')
    end

    it 'returns a new page with default params when id is blank' do
      locale = create(:locale)
      site = create(:site, locales: [locale])

      fresh = site.pages.new_or_clone(nil, publish: false)
      expect(fresh).to be_new_record
      expect(fresh.publish).to eq(false)
    end
  end

  describe '.import' do
    it 'imports page with i18ns, rewrites upload paths, and maps related_files via ImportContext' do
      locale = create(:locale)
      site = create(:site, locales: [locale])
      user = create(:user)
      repo = File.open(Rails.root.join('app/assets/images/mime_list/png.png')) do |file|
        create(:repository, site: site, archive: file)
      end
      import_context = Weby::ImportContext.new
      import_context.register_repository('100', repo.id)

      expect do
        site.pages.import(
          {
            'page' => {
              'id' => 999,
              'user_id' => user.id,
              'publish' => true,
              'i18ns' => [
                { 'locale_id' => locale.id, 'title' => 'Importada', 'text' => '<img src="/up/123/o/pic.png">' }
              ],
              'related_files' => [{ 'id' => 100 }]
            }
          },
          site_id: site.id,
          import_context: import_context
        )
      end.to change(Page, :count).by(1)

      imported = site.pages.last
      expect(imported.id).not_to eq(999)
      expect(imported.i18ns.first.text).to include("/up/#{site.id}/o/pic.png")
      expect(imported.related_file_ids).to eq([repo.id])
    end
  end

  describe '.get_pages_db (DT-03)' do
    let(:locale) { create(:locale) }
    let(:site) { create(:site, locales: [locale]) }

    it 'orders by whitelisted column and direction' do
      relation = Page.get_pages_db(site, sort_column: 'pages.view_count', sort_direction: 'asc', page: 1, per_page: 10)
      expect(relation.to_sql).to include('pages.view_count asc')
    end

    it 'sanitizes SQL injection and blank sort inputs to safe defaults' do
      relation = Page.get_pages_db(site, sort_column: '(SELECT pg_sleep(5))', sort_direction: 'desc; DROP TABLE users--', page: 1, per_page: 10)
      expect(relation.to_sql).to include('pages.created_at desc')
      expect(relation.to_sql).not_to include('pg_sleep')
      expect(relation.to_sql).not_to include('DROP TABLE')

      blank_relation = Page.get_pages_db(site, sort_column: nil, sort_direction: nil, page: 1, per_page: 10)
      expect(blank_relation.to_sql).to include('pages.created_at desc')
    end
  end
end
