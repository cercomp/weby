require 'spec_helper'
require 'active_support/all'
require 'action_view'
require File.expand_path('../../../lib/weby/media_variant_processor', __dir__)
require File.expand_path('../../../lib/weby/shrine_bridge', __dir__)
require File.expand_path('../../../app/helpers/repository_helper', __dir__)

RSpec.describe 'Uploads Wave 1: no duplicate ImageMagick, WebP crop/serving, dual-read and format_for_custom' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }

  describe Weby::MediaVariantProcessor do
    it 'uses square crop geometry (#) for :t WebP styles in Repository and AlbumPhoto' do
      expect(described_class::REPOSITORY_WEBP_STYLES[:t]).to eq('320x320#')
      expect(described_class::ALBUM_PHOTO_WEBP_STYLES[:t]).to eq('320x320#')
    end

    it 'builds vipsthumbnail command with --crop attention for # styles and without --crop for fit styles' do
      crop_cmd = described_class.build_vipsthumbnail_cmd('/tmp/src.jpg', '/tmp/t.webp', '160x160#')
      expect(crop_cmd).to eq(['vipsthumbnail', '/tmp/src.jpg', '--size', '160x160', '--crop', 'attention', '--output', '/tmp/t.webp[Q=80,strip]'])

      fit_cmd = described_class.build_vipsthumbnail_cmd('/tmp/src.jpg', '/tmp/m.webp', '400x300')
      expect(fit_cmd).to eq(['vipsthumbnail', '/tmp/src.jpg', '--size', '400x300', '--output', '/tmp/m.webp[Q=80,strip]'])
    end

    it 'does NOT call archive.reprocess! by default (eliminates duplicate ImageMagick execution)' do
      archive = double('archive')
      expect(archive).not_to receive(:reprocess!)

      repo = double('repository', class: double(name: 'Repository'), image?: true, archive: archive)
      allow(described_class).to receive(:vips_available?).and_return(true)
      allow(described_class).to receive(:generate_webp_derivatives).and_return({ t: '/tmp/t.webp', m: '/tmp/m.webp' })
      allow(described_class).to receive(:record_webp_derivatives!).and_return(true)

      expect(described_class.process!(repo, generate_webp: true)).to be(true)
    end

    it 'calls archive.reprocess! only when reprocess_legacy: true is explicitly requested' do
      archive = double('archive')
      expect(archive).to receive(:reprocess!).once

      repo = double('repository', class: double(name: 'Repository'), image?: true, archive: archive)
      allow(described_class).to receive(:vips_available?).and_return(false)

      expect(described_class.process!(repo, generate_webp: false, reprocess_legacy: true)).to be(true)
    end

    it 'does NOT call image.reprocess! by default for AlbumPhoto' do
      image = double('image')
      expect(image).not_to receive(:reprocess!)

      photo = double('album_photo', class: double(name: 'AlbumPhoto'), image: image)
      allow(described_class).to receive(:vips_available?).and_return(true)
      allow(described_class).to receive(:generate_webp_derivatives).and_return({ t: '/tmp/t.webp', f: '/tmp/f.webp' })
      allow(described_class).to receive(:record_webp_derivatives!).and_return(true)

      expect(described_class.process!(photo, generate_webp: true)).to be(true)
    end

    it 'persists webp_styles alongside deterministic Shrine metadata without clobbering existing fields' do
      saved_payload = nil
      repo = double(
        'repository',
        id: 42,
        class: double(name: 'Repository'),
        site_id: 2,
        archive_file_name: 'campus.jpg',
        archive_file_size: 12_345,
        archive_content_type: 'image/jpeg',
        archive_data: {}
      )
      allow(repo).to receive(:update_column) { |col, val| saved_payload = [col, val] }

      expect(described_class.record_webp_derivatives!(repo, :archive_data, [:m, :t])).to be(true)
      expect(saved_payload[0]).to eq(:archive_data)
      expect(saved_payload[1]['id']).to eq('2/o/campus.jpg')
      expect(saved_payload[1]['webp_styles']).to eq(%w[m t])
    end
  end

  describe 'Models & ProcessMediaVariantsJob Wave 1 invariants' do
    it 'removes re-encoding convert_options on :o for Repository and AlbumPhoto' do
      repo_src = File.read(File.join(repo_root, 'app/models/repository.rb'))
      photo_src = File.read(File.join(repo_root, 'app/models/album_photo.rb'))

      expect(repo_src).not_to match(/o:\s*["']-quality 90["']/)
      expect(photo_src).not_to match(/o:\s*["']-quality 80["']/)
    end

    it 'defines a single Repository#as_json using dual-read archive_url across all variants' do
      repo_src = File.read(File.join(repo_root, 'app/models/repository.rb'))
      expect(repo_src.scan(/^\s*def as_json\b/).size).to eq(1)
      expect(repo_src).to include('json[:archive_url] = archive_url(:o)')
      expect(repo_src).to include('json[:original_path] = archive_url(:o)')
      expect(repo_src).to include('json[:medium_path] = archive_url(:m)')
      expect(repo_src).to include('def webp_available_for?(style)')
    end

    it 'forwards reprocess_legacy: false in ProcessMediaVariantsJob' do
      job_src = File.read(File.join(repo_root, 'app/jobs/process_media_variants_job.rb'))
      expect(job_src).to include('def perform(model_name, record_id, generate_webp: true, reprocess_legacy: false)')
      expect(job_src).to include('reprocess_legacy: reprocess_legacy')
    end
  end

  describe RepositoryHelper do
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

    describe '#weby_file_view' do
      let(:raster_file) do
        double(
          'repository',
          archive_content_type: 'image/jpeg',
          archive_file_name: 'foto.jpg',
          description: 'Foto campus',
          title: 'Campus',
          image?: true
        )
      end

      before do
        allow(raster_file).to receive(:archive_url) { |fmt = :o| "/up/2/#{fmt}/foto.jpg" }
        allow(raster_file).to receive(:webp_available_for?) { |fmt| %i[t i l m].include?(fmt.to_sym) }
      end

      after do
        ENV.delete('WEBY_SERVE_WEBP')
      end

      it 'uses Shrine dual-read archive_url, renders <picture> WebP source and lazy loading when WebP is available' do
        html = helper.weby_file_view(raster_file, :m, 300, nil, as: 'image')

        expect(html).to include('<picture>')
        expect(html).to include('<source srcset="/up/2/m/foto.webp" type="image/webp"')
        expect(html).to include('src="/up/2/m/foto.jpg"')
        expect(html).to include('loading="lazy"')
        expect(html).to include('decoding="async"')
      end

      it 'skips <picture> WebP for legacy images without webp_styles (prevents 404s)' do
        allow(raster_file).to receive(:webp_available_for?).and_return(false)
        html = helper.weby_file_view(raster_file, :m, 300, nil, as: 'image')

        expect(html).not_to include('<picture>')
        expect(html).to include('src="/up/2/m/foto.jpg"')
      end

      it 'honors WEBY_SERVE_WEBP=false kill-switch and loading override' do
        ENV['WEBY_SERVE_WEBP'] = 'false'
        html = helper.weby_file_view(raster_file, :m, 300, nil, as: 'image', loading: 'eager')

        expect(html).not_to include('<picture>')
        expect(html).to include('loading="eager"')
      end

      it 'skips <picture> when format is :o or when data-contrast-src is present (preserves high-contrast toggle)' do
        html_orig = helper.weby_file_view(raster_file, :o, nil, nil, as: 'image')
        expect(html_orig).not_to include('<picture>')

        html_contrast = helper.weby_file_view(raster_file, :m, nil, nil, as: 'image', data: { contrast_src: '/up/2/m/foto-hc.jpg' })
        expect(html_contrast).not_to include('<picture>')
        expect(html_contrast).to include('data-contrast-src="/up/2/m/foto-hc.jpg"')
      end

      it 'uses archive_url for link_viewer href as well' do
        html = helper.weby_file_view(raster_file, :t, 64, 64, as: 'link')
        expect(html).to include('href="/up/2/o/foto.jpg"')
        expect(html).to include('<source srcset="/up/2/t/foto.webp" type="image/webp"')
      end
    end

    describe '#format_for_custom' do
      before do
        fake_repo = Class.new do
          def self.attachment_definitions
            {
              archive: {
                styles: {
                  o: 'original',
                  t: '160x160#',
                  m: '400x300',
                  i: '95x70',
                  l: '190x140'
                }
              }
            }
          end
        end
        stub_const('Repository', fake_repo)
      end

      it 'picks the smallest bounding-box style in ascending area order when both dimensions are provided' do
        expect(helper.send(:format_for_custom, 80, 60, nil)).to eq(:i)
        expect(helper.send(:format_for_custom, 150, 120, nil)).to eq(:l)
        expect(helper.send(:format_for_custom, 300, 200, nil)).to eq(:m)
        expect(helper.send(:format_for_custom, 600, 300, nil)).to eq(:o)
      end

      it 'falls back to :o for height-only panoramic banners instead of downscaling to :l' do
        expect(helper.send(:format_for_custom, nil, 100, nil)).to eq(:o)
        expect(helper.send(:format_for_custom, '', '100', nil)).to eq(:o)
      end

      it 'uses the minimum side safely for width-only sizing' do
        expect(helper.send(:format_for_custom, 60, nil, nil)).to eq(:i)
        expect(helper.send(:format_for_custom, 100, nil, nil)).to eq(:l)
        expect(helper.send(:format_for_custom, 250, nil, nil)).to eq(:m)
        expect(helper.send(:format_for_custom, 350, nil, nil)).to eq(:o)
        expect(helper.send(:format_for_custom, nil, nil, nil)).to eq(:o)
      end
    end
  end
end
