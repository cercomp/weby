# frozen_string_literal: true

require 'spec_helper'
require 'terser'

RSpec.describe 'TinyMCE mceAdvance menubar configuration (Pages, News, Events)' do
  let(:tinymce_init_path) do
    File.expand_path('../../../lib/assets/javascripts/init/tinymce.js', __dir__)
  end
  let(:source) { File.read(tinymce_init_path) }

  it 'keeps full menubar (edit format insert table view) on mceAdvance without overriding menu:' do
    advance_block = source[/tinymce\.init\(\{\s*selector:\s*'textarea\.mceAdvance'.*?\}\);/m]
    expect(advance_block).not_to be_nil
    expect(advance_block).to include('menubar: "edit format insert table view"')
    expect(advance_block).not_to match(/^\s*menu\s*:/m)
  end

  it 'preserves style_formats, style_formats_merge and templates on mceAdvance' do
    advance_block = source[/tinymce\.init\(\{\s*selector:\s*'textarea\.mceAdvance'.*?\}\);/m]
    expect(advance_block).to include("title: 'Outros'")
    expect(advance_block).to include('style_formats_merge: true')
    expect(advance_block).to include('Card Equipe Horizontal')
  end

  it 'minifies lib/assets/javascripts/init/tinymce.js cleanly with Terser' do
    minified = Terser.compile(source)
    expect(minified).to include('textarea.mceAdvance')
    expect(minified).to include('edit format insert table view')
  end
end
