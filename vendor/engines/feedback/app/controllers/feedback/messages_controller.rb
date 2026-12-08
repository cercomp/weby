module Feedback
  class MessagesController < Feedback::ApplicationController
    layout :choose_layout

    before_action :get_groups, only: [:new, :create]

    respond_to :html

    def new
      @message = Message.new(name: t('.feedback'))
      @extension = current_site.extensions.find_by(name: 'feedback')
      @form_token = Weby::FormGuard.signed_form_token(scope: feedback_guard_scope)
    end

    def create
      @message = Message.new(message_params)
      @message.site = current_site
      @extension = current_site.extensions.find_by(name: 'feedback')
      @form_token = Weby::FormGuard.signed_form_token(scope: feedback_guard_scope)

      if Weby::FormGuard.bot_request?(request)
        Rails.logger.warn("[Feedback::AntiSpam] Blocked bot request on site=#{current_site.id} ip=#{request.remote_ip}")
        return head :forbidden
      end

      if Weby::FormGuard.honeypot_triggered?(params)
        Rails.logger.warn("[Feedback::AntiSpam] Honeypot triggered on site=#{current_site.id} ip=#{request.remote_ip}")
        @captcha_errors = t('simple_captcha.captcha_code')
        return render 'new', status: :unprocessable_entity
      end

      if Weby::FormGuard.submitted_too_fast?(params[:form_token], scope: feedback_guard_scope)
        Rails.logger.warn("[Feedback::AntiSpam] Fast/invalid form token on site=#{current_site.id} ip=#{request.remote_ip}")
        @captcha_errors = t('simple_captcha.captcha_code')
        return render 'new', status: :unprocessable_entity
      end

      if Weby::FormGuard.rate_limited?(
        scope: feedback_guard_scope,
        identifier: request.remote_ip,
        limit: Weby::FormGuard.feedback_rate_limit,
        window_seconds: Weby::FormGuard.feedback_rate_window
      )
        Rails.logger.warn("[Feedback::AntiSpam] Rate limit exceeded on site=#{current_site.id} ip=#{request.remote_ip}")
        @captcha_errors = t('feedback.rate_limited', default: 'Limite de envios atingido. Aguarde alguns minutos e tente novamente.')
        return render 'new', status: :too_many_requests
      end

      if simple_captcha_valid?
        Weby::FormGuard.consume_captcha!(params)
        if @message.save
          recipients = if @groups.empty?
            current_site.users.no_admin.actives.pluck(:email)
          else
            @message.groups.where(site_id: current_site.id).flat_map(&:emails_array)
          end
          recipients = Weby::FormGuard.sanitize_email_list(recipients)
          FeedbackMailer.send_feedback(@message, recipients, current_site).deliver_now if recipients.any?
        else
          render 'new'
        end
      else
        @captcha_errors = t('simple_captcha.captcha_code')
        render 'new'
      end
    end

    private

    def feedback_guard_scope
      "feedback:#{current_site.id}"
    end

    def get_groups
      @groups = current_site.groups.order(position: :asc)
    end

    def message_params
      params.require(:message).permit(:name, :email, :subject, :message, { group_ids: [] })
    end
  end
end
