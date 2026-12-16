# frozen_string_literal: true

require 'spec_helper'

RSpec.describe 'BUG-20261216-YWUQ: /events webcomponents-lite polyfill avoids unsafe Location header read' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }
  let(:events_index_view) { File.join(repo_root, 'vendor/engines/calendar/app/views/calendar/events/index.html.erb') }
  let(:view_source) { File.read(events_index_view) }

  describe 'reproduction: avoids webcomponentsjs 1.0.1 html-imports getResponseHeader(Location) bug' do
    it 'does not load legacy webcomponentsjs 1.0.1' do
      expect(view_source).not_to include('webcomponentsjs/1.0.1/webcomponents-lite.js')
    end

    it 'loads webcomponentsjs 1.3.3 webcomponents-lite.js which prefers xhr.responseURL' do
      expect(view_source).to include('https://cdnjs.cloudflare.com/ajax/libs/webcomponentsjs/1.3.3/webcomponents-lite.js')
    end
  end

  describe 'regression: preserves legacy ufg-eventos component without enabling calendar modernization' do
    it 'keeps the ufg-eventos HTML import, custom element and theme CSS custom properties' do
      expect(view_source).to include('<link rel="import" href="https://cercomp.github.io/ufg-eventos/ufg-eventos.html">')
      expect(view_source).to include('<ufg-eventos></ufg-eventos>')
      expect(view_source).to include('--event-bg: var(--bg, white);')
    end
  end
end
