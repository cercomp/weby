# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Weby::SafeHashSerializer do
  describe '.parse' do
    it 'returns an empty hash for nil or blank strings' do
      expect(described_class.parse(nil)).to eq({})
      expect(described_class.parse('')).to eq({})
      expect(described_class.parse('   ')).to eq({})
      expect(described_class.parse(nil, indifferent: true)).to be_a(ActiveSupport::HashWithIndifferentAccess)
    end

    it 'parses canonical JSON objects' do
      json = '{"pages":["index","show"],"nested":{"pt-BR":"Olá"}}'
      result = described_class.parse(json)

      expect(result).to eq('pages' => %w[index show], 'nested' => { 'pt-BR' => 'Olá' })
    end

    it 'parses legacy Ruby Hash strings with hash rockets, symbols, booleans, nil, numbers, and escapes' do
      legacy = '{:menu_id=>"42", :publish=>true, :empty=>nil, :count=>-5, :ratio=>1.5, ' \
               ':body=>{"pt-BR"=>"<p class=\\"lead\\">Olá\\nMundo</p>"}, ' \
               ':photo_ids=>["1", "2"], :disabled=>false, :"x-custom"=>"ok"}'

      result = described_class.parse(legacy, indifferent: true)

      expect(result[:menu_id]).to eq('42')
      expect(result['menu_id']).to eq('42')
      expect(result[:publish]).to eq(true)
      expect(result[:disabled]).to eq(false)
      expect(result[:empty]).to be_nil
      expect(result[:count]).to eq(-5)
      expect(result[:ratio]).to eq(1.5)
      expect(result[:body]['pt-BR']).to eq("<p class=\"lead\">Olá\nMundo</p>")
      expect(result[:photo_ids]).to eq(%w[1 2])
      expect(result['x-custom']).to eq('ok')
    end

    it 'parses legacy Ruby 1.9+ label syntax' do
      legacy = '{menu_id: "10", visible: true}'
      result = described_class.parse(legacy, indifferent: true)

      expect(result[:menu_id]).to eq('10')
      expect(result[:visible]).to eq(true)
    end

    it 'blocks executable Ruby code payloads without executing them' do
      malicious_payloads = [
        'system("id")',
        '{:a => system("id")}',
        '{:a => `whoami`}',
        '{:a => "#{1 + 1}"}',
        '{:a => Kernel.exec("id")}',
        '{:a => ENV["SECRET_KEY_BASE"]}',
        '{:a => File.read("/etc/passwd")}',
        '{:a => 1}; system("id")',
        'eval("1+1")',
        '[1, 2, 3]'
      ]

      malicious_payloads.each do |payload|
        expect { described_class.parse(payload) }.to raise_error(Weby::SafeHashSerializer::UnsafePayloadError),
          "Expected payload to be rejected: #{payload}"
      end
    end
  end

  describe '.dump' do
    it 'serializes hashes and ActionController::Parameters as valid JSON' do
      dumped = described_class.dump({ menu_id: '12', body: { 'pt-BR' => 'Texto' } })
      expect(described_class.json_object?(dumped)).to be(true)
      expect(JSON.parse(dumped)).to eq('menu_id' => '12', 'body' => { 'pt-BR' => 'Texto' })
    end

    it 'round-trips safely between dump and parse' do
      original = { 'pages' => %w[index show], 'skins' => ['edit'] }
      dumped = described_class.dump(original)
      expect(described_class.parse(dumped)).to eq(original)
    end
  end
end
