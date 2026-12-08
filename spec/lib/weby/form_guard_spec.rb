require 'rails_helper'

RSpec.describe Weby::FormGuard do
  describe '.valid_single_email?' do
    it 'accepts valid single email addresses' do
      expect(described_class.valid_single_email?('usuario@ufg.br')).to be(true)
      expect(described_class.valid_single_email?('  nome.sobrenome+tag@sistemas.ufg.br  ')).to be(true)
    end

    it 'rejects comma-separated lists, header injection, and malformed addresses' do
      expect(described_class.valid_single_email?('a@ufg.br, b@example.com')).to be(false)
      expect(described_class.valid_single_email?("a@ufg.br\r\nBcc: victim@example.com")).to be(false)
      expect(described_class.valid_single_email?('a@ufg.br; b@example.com')).to be(false)
      expect(described_class.valid_single_email?('not-an-email')).to be(false)
      expect(described_class.valid_single_email?('')).to be(false)
      expect(described_class.valid_single_email?("#{'a' * 250}@ufg.br")).to be(false)
    end
  end

  describe '.sanitize_email_list' do
    it 'strips trailing commas, removes invalid entries, and deduplicates' do
      result = described_class.sanitize_email_list('cercomp@catalao.ufg.br, invalid, cercomp@catalao.ufg.br; suporte@ufg.br, ')
      expect(result).to eq(['cercomp@catalao.ufg.br', 'suporte@ufg.br'])
    end
  end

  describe '.sanitize_header' do
    it 'removes line breaks and control characters and truncates' do
      raw = "Assunto\r\nBcc: x@y.com\t\x00teste"
      expect(described_class.sanitize_header(raw, max_length: 25)).to eq('Assunto Bcc: x@y.com test')
    end
  end

  describe '.honeypot_triggered?' do
    it 'returns false when hidden trap field is blank and true when populated' do
      expect(described_class.honeypot_triggered?({})).to be(false)
      expect(described_class.honeypot_triggered?(website_url: '   ')).to be(false)
      expect(described_class.honeypot_triggered?(website_url: 'http://spam.example')).to be(true)
    end
  end

  describe '.signed_form_token and .submitted_too_fast?' do
    it 'rejects fast, tampered, missing, or expired tokens and accepts valid ones' do
      now = 1_765_200_000
      token = described_class.signed_form_token(scope: 'feedback:1', issued_at: now)

      expect(described_class.submitted_too_fast?(token, scope: 'feedback:1', min_seconds: 3, now: now + 1)).to be(true)
      expect(described_class.submitted_too_fast?(token, scope: 'feedback:1', min_seconds: 3, now: now + 5)).to be(false)
      expect(described_class.submitted_too_fast?(token, scope: 'feedback:2', min_seconds: 3, now: now + 5)).to be(true)
      expect(described_class.submitted_too_fast?("#{now}.tampered", scope: 'feedback:1', min_seconds: 3, now: now + 5)).to be(true)
      expect(described_class.submitted_too_fast?(nil, scope: 'feedback:1', min_seconds: 3, now: now + 5)).to be(true)
      expect(described_class.submitted_too_fast?(token, scope: 'feedback:1', min_seconds: 3, max_age: 60, now: now + 120)).to be(true)
    end
  end

  describe '.rate_limited?' do
    it 'enforces configured threshold using Redis or Rails.cache' do
      fake_store = ActiveSupport::Cache::MemoryStore.new
      allow(Weby).to receive(:redis).and_return(nil)
      allow(Rails).to receive(:cache).and_return(fake_store)

      expect(described_class.rate_limited?(scope: 'feedback:1', identifier: '10.0.0.1', limit: 2, window_seconds: 60)).to be(false)
      expect(described_class.rate_limited?(scope: 'feedback:1', identifier: '10.0.0.1', limit: 2, window_seconds: 60)).to be(false)
      expect(described_class.rate_limited?(scope: 'feedback:1', identifier: '10.0.0.1', limit: 2, window_seconds: 60)).to be(true)
      expect(described_class.rate_limited?(scope: 'feedback:1', identifier: '10.0.0.2', limit: 2, window_seconds: 60)).to be(false)
    end
  end

  describe '.bot_request?' do
    it 'blocks blank or crawler user-agents and allows normal browsers' do
      bot_req = instance_double(ActionDispatch::Request, user_agent: 'Googlebot/2.1')
      blank_req = instance_double(ActionDispatch::Request, user_agent: '')
      human_req = instance_double(ActionDispatch::Request, user_agent: 'Mozilla/5.0 (X11; Linux x86_64) Firefox/130.0')

      expect(described_class.bot_request?(bot_req)).to be(true)
      expect(described_class.bot_request?(blank_req)).to be(true)
      expect(described_class.bot_request?(human_req)).to be(false)
    end
  end
end
