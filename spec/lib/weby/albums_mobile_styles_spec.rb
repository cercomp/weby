require 'spec_helper'
require 'sassc'

RSpec.describe 'Albums list (/albums) mobile responsive styles' do
  THEMES = %w[ufg2 alternative level2 level3].freeze

  def compile_pages_scss(theme)
    path = File.expand_path("../../../lib/weby/themes/#{theme}/assets/stylesheets/theme/_pages.scss", __dir__)
    scss = File.read(path)
    # Replace Sprockets helper asset-url(...) for standalone SassC compilation in unit tests
    standalone_scss = scss.gsub(/asset-url\(/, 'url(')
    SassC::Engine.new(standalone_scss, syntax: :scss).render
  end

  THEMES.each do |theme|
    context "theme #{theme}" do
      let(:compiled_css) { compile_pages_scss(theme) }

      it 'compiles _pages.scss cleanly without syntax errors' do
        expect(compiled_css).to include('#content .albums_list_container')
      end

      it 'styles .albums-list (hyphenated) instead of typo .albums_list' do
        expect(compiled_css).to include('#content .albums_list_container .albums-list ul.pagination')
        expect(compiled_css).not_to include('.albums_list ul.pagination')
      end

      it 'makes .albums_list_container full-width with border-box below desktop breakpoint' do
        expect(compiled_css).to match(
          /@media\s*\(max-width:\s*(?:940|1110)px\)\s*\{[^}]*#content\s+\.albums_list_container[^}]*width:\s*100%;/m
        )
        expect(compiled_css).to match(
          /@media\s*\(max-width:\s*(?:940|1110)px\)\s*\{[^}]*#content\s+\.albums_list_container[^}]*box-sizing:\s*border-box;/m
        )
      end

      it 'makes the search form and input#search fluid on mobile (<= 600px)' do
        mobile_block = compiled_css[/@media\s*\(max-width:\s*600px\)\s*\{.*\z/m]
        expect(mobile_block).not_to be_nil
        expect(mobile_block).to match(/#content\s+\.albums_list_container\s+form\s*\{[^}]*width:\s*100%;/m)
        expect(mobile_block).to match(/#content\s+\.albums_list_container\s+\.input-append\.search-field-button\s+input#search\s*\{[^}]*width:\s*100%;/m)
        expect(mobile_block).to match(/#content\s+\.albums_list_container\s+\.toggle-advanced-search\s*\{[^}]*left:\s*auto;/m)
      end

      it 'compacts and resets padding on .albums-list ul.pagination on mobile (<= 600px)' do
        mobile_block = compiled_css[/@media\s*\(max-width:\s*600px\)\s*\{.*\z/m]
        expect(mobile_block).not_to be_nil
        expect(mobile_block).to match(/#content\s+\.albums_list_container\s+\.albums-list\s+ul\.pagination\s*\{[^}]*padding:\s*0;/m)
        expect(mobile_block).to match(/#content\s+\.albums_list_container\s+\.albums-list\s+ul\.pagination\s+li\.page\s+a[^}]*min-width:\s*34px;/m)
        expect(mobile_block).to match(/#content\s+\.albums_list_container\s+\.albums-list\s+ul\.pagination\s+li\.page\s+a[^}]*height:\s*34px;/m)
      end
    end
  end
end
