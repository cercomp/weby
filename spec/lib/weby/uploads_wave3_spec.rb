require 'spec_helper'
require 'yaml'
require 'active_support/all'
require 'action_view'
require File.expand_path('../../../lib/weby/shrine_bridge', __dir__)
require File.expand_path('../../../lib/weby/media_variant_processor', __dir__)
require File.expand_path('../../../app/helpers/repository_helper', __dir__)

RSpec.describe 'Uploads Wave 3: lean HiDPI variant grid (o, t, m, g), zero-break v2 aliases and responsive srcset' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }

  describe 'Modern HiDPI variant grids' do
    it 'configures lean 3-variant grid in MediaVariantProcessor for Repository and AlbumPhoto' do
      expect(Weby::MediaVariantProcessor::REPOSITORY_WEBP_STYLES).to eq(
        t: '320x320#',
        m: '800x600',
        g: '1600x1200'
      )
      expect(Weby::MediaVariantProcessor::ALBUM_PHOTO_WEBP_STYLES).to eq(
        t: '320x320#',
        f: '1200x900'
      )
    end

    it 'declares the lean v2 styles in Repository and AlbumPhoto models' do
      repo_src = File.read(File.join(repo_root, 'app/models/repository.rb'))
      expect(repo_src).to include('t: "320x320#"')
      expect(repo_src).to include('m: "800x600"')
      expect(repo_src).to include('g: "1600x1200"')
      expect(repo_src).not_to include('i: "95x70"')
      expect(repo_src).not_to include('l: "190x140"')
      expect(repo_src).to include('json[:large_path] = archive_url(:g)')

      photo_src = File.read(File.join(repo_root, 'app/models/album_photo.rb'))
      expect(photo_src).to include('t: "320x320#"')
      expect(photo_src).to include('f: "1200x900"')
    end
  end

  describe 'Zero-break ShrineBridge v2 style aliasing' do
    it 'preserves legacy :i and :l URLs for historical records without variant_schema v2' do
      legacy_data = { 'id' => '2/o/antiga.jpg' }
      expect(Weby::ShrineBridge.url_for(legacy_data, style: :i)).to eq('/up/2/i/antiga.jpg')
      expect(Weby::ShrineBridge.url_for(legacy_data, style: :l)).to eq('/up/2/l/antiga.jpg')
      expect(Weby::ShrineBridge.url_for(legacy_data, style: :m)).to eq('/up/2/m/antiga.jpg')
    end

    it 'maps :i -> :t and :l -> :m transparently for v2 records and supports :g' do
      v2_data = { 'id' => '2/o/nova.jpg', 'variant_schema' => 'v2' }
      expect(Weby::ShrineBridge.url_for(v2_data, style: :i)).to eq('/up/2/t/nova.jpg')
      expect(Weby::ShrineBridge.url_for(v2_data, style: :l)).to eq('/up/2/m/nova.jpg')
      expect(Weby::ShrineBridge.url_for(v2_data, style: :t)).to eq('/up/2/t/nova.jpg')
      expect(Weby::ShrineBridge.url_for(v2_data, style: :m)).to eq('/up/2/m/nova.jpg')
      expect(Weby::ShrineBridge.url_for(v2_data, style: :g)).to eq('/up/2/g/nova.jpg')
    end
  end

  describe 'RepositoryHelper Wave 3 responsive srcset and v2 sizing' do
    let(:helper) do
      Class.new do
        include ActionView::Helpers::TagHelper
        include ActionView::Helpers::AssetTagHelper
        include ActionView::Helpers::UrlHelper
        include ActionView::Helpers::OutputSafetyHelper
        include ActionView::Context
        include RepositoryHelper

        def t(key)
          key.to_s
        end

        def compute_asset_path(source, _options = {})
          source
        end
      end.new
    end

    before do
      fake_repo = Class.new do
        def self.attachment_definitions
          {
            archive: {
              styles: {
                o: 'original',
                t: '320x320#',
                m: '800x600',
                g: '1600x1200'
              }
            }
          }
        end
      end
      stub_const('Repository', fake_repo)
    end

    it 'emits multi-resolution WebP srcset (800w, 1600w) when both :m and :g WebP exist' do
      v2_file = double(
        'repository',
        archive_content_type: 'image/jpeg',
        archive_file_name: 'capa.jpg',
        description: 'Capa',
        title: 'Capa',
        image?: true
      )
      allow(v2_file).to receive(:effective_style) { |fmt| fmt.to_sym }
      allow(v2_file).to receive(:archive_url) { |fmt = :o| "/up/2/#{fmt}/capa.jpg" }
      allow(v2_file).to receive(:webp_available_for?) { |fmt| %i[t m g].include?(fmt.to_sym) }

      html = helper.weby_file_view(v2_file, :m, 380, nil, as: 'image')
      expect(html).to include('<picture>')
      expect(html).to include('srcset="/up/2/m/capa.webp 800w, /up/2/g/capa.webp 1600w"')
      expect(html).to include('sizes="380px"')
      expect(html).to include('src="/up/2/m/capa.jpg"')
    end

    it 'closes the 400px->original gap in format_for_custom by selecting :m (800x600) and :g (1600x1200)' do
      expect(helper.send(:format_for_custom, 600, 400, nil)).to eq(:m)
      expect(helper.send(:format_for_custom, 1200, 800, nil)).to eq(:g)
      expect(helper.send(:format_for_custom, 2000, 1200, nil)).to eq(:o)
      expect(helper.send(:format_for_custom, nil, 100, nil)).to eq(:o)
    end

    it 'resolves dimension_for_size for v2 styles including # crops and legacy aliases (:i, :l)' do
      expect(helper.send(:dimension_for_size, :t)).to eq(%w[320 320])
      expect(helper.send(:dimension_for_size, :m)).to eq(%w[800 600])
      expect(helper.send(:dimension_for_size, :g)).to eq(%w[1600 1200])
      expect(helper.send(:dimension_for_size, :i)).to eq(%w[320 320])
      expect(helper.send(:dimension_for_size, :l)).to eq(%w[800 600])
    end
  end

  describe 'Views, image_size_picker and Help Center guides' do
    it 'replaces legacy :i with :t + object-fit: cover in admin selectors and site_avatar_tag' do
      %w[
        app/views/sites/admin/repositories/_list_popup.html.erb
        app/views/sites/admin/repositories/_repo.html.erb
        app/views/sites/admin/repositories/_link_to_add_files_multiple.html.erb
        app/views/sites/admin/repositories/_link_to_add_files_uniq.html.erb
        app/helpers/application_helper.rb
      ].each do |rel|
        src = File.read(File.join(repo_root, rel))
        expect(src).to include('object-fit: cover'), "Expected #{rel} to apply object-fit: cover"
        expect(src).not_to match(/weby_file_view\([^)]*,\s*:i\b/), "Expected #{rel} not to request legacy :i"
      end
    end

    it 'replaces legacy :l with :m in journal and calendar show/newsletter views' do
      %w[
        vendor/engines/journal/app/views/journal/news/show.html.erb
        vendor/engines/journal/app/views/journal/admin/news/_show.html.erb
        vendor/engines/journal/app/views/journal/newsletter_mailer/news_email.html.erb
        vendor/engines/calendar/app/views/calendar/events/show.html.erb
        vendor/engines/calendar/app/views/calendar/admin/events/show.html.erb
      ].each do |rel|
        src = File.read(File.join(repo_root, rel))
        expect(src).to match(/weby_file_view\([^)]*,\s*:m\b/), "Expected #{rel} to use :m"
        expect(src).not_to match(/weby_file_view\([^)]*,\s*:l\b/), "Expected #{rel} not to request legacy :l"
      end
    end

    it 'updates _image_size_picker with clear HiDPI labels and keeps guides.yml valid' do
      picker = File.read(File.join(repo_root, 'app/views/sites/admin/repositories/_image_size_picker.html.erb'))
      expect(picker).to include('Miniatura (320×320)')
      expect(picker).to include('Média (800×600)')
      expect(picker).to include('Grande (1600×1200)')

      guides = YAML.load_file(File.join(repo_root, 'config/help_center/guides.yml'))
      titles = guides['changelog'].map { |e| e['title'] }
      expect(titles).to include('Imagens mais nítidas (HiDPI/WebP), envio direto ao storage e novos tamanhos no seletor')
    end
  end
end
