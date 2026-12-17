# frozen_string_literal: true

require 'spec_helper'
require 'sassc'

RSpec.describe 'BUG-20261214-UBKA: theme color palette swatches in Configurar Tema' do
  let(:repo_root) { File.expand_path('../../..', __dir__) }
  let(:custom_colors_scss) { File.join(repo_root, 'app/assets/stylesheets/admin/custom_colors.scss') }
  let(:application_scss) { File.join(repo_root, 'app/assets/stylesheets/application.css.scss') }
  let(:edit_view) { File.join(repo_root, 'app/views/sites/admin/skins/edit.html.erb') }

  let(:compiled_css) do
    SassC::Engine.new(File.read(custom_colors_scss), syntax: :scss).render
  end

  describe 'reproduction: palette container and swatch styles exist and compile cleanly' do
    it 'imports admin/custom_colors in application.css.scss' do
      expect(File.read(application_scss)).to include('@import "admin/custom_colors";')
    end

    it 'renders .color-pick-container as a flex wrap swatch grid in compiled CSS' do
      expect(compiled_css).to match(/\.color-pick-container\s*\{[^}]*display:\s*flex;[^}]*flex-wrap:\s*wrap;/m)
    end

    it 'hides native radio inputs visually and styles swatch labels as circular buttons' do
      expect(compiled_css).to match(/\.color-pick-container\s+\.color-pick-option\s+input\[type="radio"\]\s*\{[^}]*position:\s*absolute;[^}]*opacity:\s*0;/m)
      expect(compiled_css).to match(/\.color-pick-container\s+\.color-pick-option\s+label\s*\{[^}]*display:\s*block;[^}]*width:\s*44px;[^}]*height:\s*44px;[^}]*border-radius:\s*50%;/m)
    end

    it 'styles selected swatch ring and checkmark and keyboard focus ring' do
      expect(compiled_css).to match(/\.color-pick-container\s+\.color-pick-option\s+input\[type="radio"\]:checked\s*\+\s*label\s*\{[^}]*box-shadow:/m)
      expect(compiled_css).to match(/\.color-pick-container\s+\.color-pick-option\s+input\[type="radio"\]:checked\s*\+\s*label::before\s*\{[^}]*content:/m)
      expect(compiled_css).to match(/\.color-pick-container\s+\.color-pick-option\s+input\[type="radio"\]:focus-visible\s*\+\s*label\s*\{[^}]*outline:/m)
    end
  end

  describe 'regression: preserves custom color form and edit view markup compatibility' do
    it 'keeps .custom-color-form and .color-picker-wrapper styles intact' do
      expect(compiled_css).to include('.custom-color-form')
      expect(compiled_css).to include('.color-picker-wrapper')
      expect(compiled_css).to include('.color-preview')
    end

    it 'matches the class hooks used in app/views/sites/admin/skins/edit.html.erb' do
      erb = File.read(edit_view)
      expect(erb).to include('class="color-pick-container"')
      expect(erb).to include('class="color-pick-option"')
      expect(erb).to include('class="custom-color-form"')
    end
  end
end
