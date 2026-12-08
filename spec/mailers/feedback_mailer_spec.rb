require 'rails_helper'

RSpec.describe Feedback::FeedbackMailer, type: :mailer do
  let(:site) { double('Site', id: 1, title: 'Portal Catalao') }
  let(:feedback) do
    Feedback::Message.new(
      name: 'Visitante',
      email: 'visitante@example.org',
      subject: "Duvida sobre edital\r\nBcc: evil@example.com",
      message: 'Ola, preciso de informacoes.'
    )
  end

  describe '#send_feedback' do
    it 'does not send Cc to the unauthenticated visitor email and sanitizes destination and subject' do
      mail = described_class.send_feedback(feedback, 'cercomp@catalao.ufg.br, ', site)

      expect(mail.to).to eq(['cercomp@catalao.ufg.br'])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
      expect(mail.reply_to).to eq(['visitante@example.org'])
      expect(mail.subject).to eq('[Fale Conosco - Portal Catalao] Duvida sobre edital Bcc: evil@example.com')
    end

    it 'returns a null mail when destination has no valid email addresses' do
      mail = described_class.send_feedback(feedback, ' , invalid-email', site)
      expect(mail.message).to be_a(ActionMailer::Base::NullMail)
    end
  end

  describe 'Model email hardening' do
    it 'rejects comma-separated multiple emails in Feedback::Message' do
      msg = Feedback::Message.new(
        name: 'Bot',
        email: 'vitima1@example.org, vitima2@example.org',
        subject: 'Teste',
        message: 'Corpo'
      )
      expect(msg).not_to be_valid
      expect(msg.errors[:email]).to be_present
    end

    it 'rejects invalid or multiple emails in Journal::Newsletter' do
      invalid = Journal::Newsletter.new(site_id: 1, email: 'a@b.com, c@d.com')
      valid = Journal::Newsletter.new(site_id: 1, email: 'aluno@ufg.br')

      expect(invalid).not_to be_valid
      expect(invalid.errors[:email]).to be_present
      expect(valid).to be_valid
    end

    it 'hardens SimpleCaptcha configuration against basic OCR' do
      expect(SimpleCaptcha.length).to be >= 6
      expect(SimpleCaptcha.distortion).to eq('high')
      expect(SimpleCaptcha.implode).to eq('medium')
    end
  end
end
