# frozen_string_literal: true

require 'yaml'

RSpec.describe 'Central de Ajuda (/help)' do
  let(:guides_path) { File.expand_path('../../config/help_center/guides.yml', __dir__) }
  let(:data) { YAML.safe_load(File.read(guides_path), permitted_classes: [], aliases: false) }
  let(:guides) { data['guides'] }
  let(:changelog) { data['changelog'] }
  let(:required_fields) { %w[id title role role_label ext time summary steps tip] }
  let(:allowed_roles) { %w[editor gestor admin] }

  it 'carrega config/help_center/guides.yml com YAML.safe_load sem aliases' do
    expect(data).to be_a(Hash)
    expect(guides).to be_an(Array)
    expect(guides).not_to be_empty
    expect(changelog).to be_an(Array)
    expect(changelog).not_to be_empty
  end

  it 'possui IDs unicos para todos os guias' do
    ids = guides.map { |g| g['id'] }
    expect(ids.uniq.length).to eq(ids.length)
  end

  it 'garante campos obrigatorios, perfis validos e passo a passo preenchido' do
    guides.each do |guide|
      required_fields.each do |field|
        expect(guide[field]).not_to be_nil, "Guia #{guide['id']} sem campo '#{field}'"
      end
      expect(allowed_roles).to include(guide['role'])
      expect(guide['steps']).to be_an(Array)
      expect(guide['steps']).not_to be_empty
      guide['steps'].each do |step|
        expect(step).to be_a(String), "Passo nao-string em #{guide['id']}: #{step.inspect}"
      end
    end
  end

  it 'registra entradas de changelog com date, title e desc' do
    changelog.each do |entry|
      expect(entry['date']).to be_a(String).and(satisfy { |v| !v.strip.empty? })
      expect(entry['title']).to be_a(String).and(satisfy { |v| !v.strip.empty? })
      expect(entry['desc']).to be_a(String).and(satisfy { |v| !v.strip.empty? })
    end
  end

  it 'mapeia form_contexts para guias validos com dicas de campos em String' do
    contexts = data['form_contexts']
    guide_ids = guides.map { |g| g['id'] }
    expect(contexts).to be_a(Hash)
    expect(contexts).to have_key('default')

    contexts.each do |ctrl, ctx|
      expect(ctx['title']).to be_a(String).and(satisfy { |v| !v.strip.empty? }), "Sem title em #{ctrl}"
      expect(guide_ids).to include(ctx['guide']), "Guia invalido '#{ctx['guide']}' em #{ctrl}"
      expect(ctx['fields']).to be_an(Array).and(be_any), "Sem fields em #{ctrl}"
      ctx['fields'].each do |field|
        expect(field['name']).to be_a(String).and(satisfy { |v| !v.strip.empty? })
        expect(field['help']).to be_a(String).and(satisfy { |v| !v.strip.empty? })
      end
    end
  end
end
