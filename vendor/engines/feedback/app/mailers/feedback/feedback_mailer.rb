module Feedback
  class FeedbackMailer < ActionMailer::Base
    def send_feedback(feedback, destination, site)
      recipients = Weby::FormGuard.sanitize_email_list(destination)
      return if recipients.empty?

      @feedback = feedback
      @site_title = site.title

      sender = ActionMailer::Base.smtp_settings[:user_name].presence || Devise.mailer_sender
      safe_reply_to = Weby::FormGuard.valid_single_email?(feedback.email) ? feedback.email.to_s.strip : nil
      safe_site_title = Weby::FormGuard.sanitize_header(site.title, max_length: 80)
      safe_subject = Weby::FormGuard.sanitize_header(feedback.subject, max_length: 150)

      mail_headers = {
        from: sender,
        to: recipients,
        subject: "[Fale Conosco - #{safe_site_title}] #{safe_subject}"
      }
      mail_headers[:reply_to] = safe_reply_to if safe_reply_to.present?

      mail(mail_headers)
    end
  end
end
