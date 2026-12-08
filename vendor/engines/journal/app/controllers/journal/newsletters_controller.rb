module Journal
  class NewslettersController < Journal::ApplicationController
    layout :choose_layout

    def new
      @comp = current_site.active_skin.components.find_by_name("newsletter")
    end

    def create
      @comp = current_site.active_skin.components.find_by_name("newsletter")
      fallback = root_url(subdomain: current_site)

      if Weby::FormGuard.bot_request?(request) || Weby::FormGuard.honeypot_triggered?(params)
        Rails.logger.warn("[Journal::NewsletterAntiSpam] Blocked automated request on site=#{current_site.id} ip=#{request.remote_ip}")
        return head :forbidden
      end

      if Weby::FormGuard.rate_limited?(
        scope: "newsletter:#{current_site.id}",
        identifier: request.remote_ip,
        limit: Weby::FormGuard.newsletter_rate_limit,
        window_seconds: Weby::FormGuard.newsletter_rate_window
      )
        Rails.logger.warn("[Journal::NewsletterAntiSpam] Rate limit exceeded on site=#{current_site.id} ip=#{request.remote_ip}")
        return redirect_back(flash: { error: t('feedback.rate_limited', default: 'Limite de envios atingido. Aguarde alguns minutos e tente novamente.') }, fallback_location: fallback)
      end

      email = params[:email].to_s.strip
      unless Weby::FormGuard.valid_single_email?(email)
        return redirect_back(flash: { error: t('error_creating_object') }, fallback_location: fallback)
      end

      if params[:opt].to_s == "delete"
        user = Newsletter.find_by(email: email, site_id: current_site.id)
        if user.present? && @comp.present?
          NewsletterMailer.delete_email(Weby::Components.factory(@comp).send_as, user, current_site).deliver_now
        end
        redirect_back(flash: { success: t('deactivation_sent_successful') }, fallback_location: fallback)
      else
        ntr = Newsletter.find_by(email: email, site_id: current_site.id)
        ntr ||= Newsletter.new(
          site_id: current_site.id,
          group: params[:group],
          email: email,
          token: Digest::SHA1.hexdigest([Time.current, SecureRandom.hex(16)].join),
          confirm: false
        )
        respond_to do |format|
          if ntr.save
            NewsletterMailer.confirm_email(ntr, current_site).deliver_now
            format.html { redirect_back(flash: { success: t('activation_sent_successful') }, fallback_location: fallback) }
            format.js
          else
            format.html { redirect_back(flash: { error: t('error_creating_object') }, fallback_location: fallback) }
            format.js
          end
        end
      end
    end

    def show
      if params[:token]
        val = params[:token].split(':')
        user = Newsletter.where("id = ? AND token = ?", val[1], val[0])[0]
        redirect_to :root, flash: { error: t('error_creating_object') } if user.nil?
        user.token = Digest::SHA1.hexdigest([Time.current, rand].join)

        case params[:id]
        when 'confirmation'
          user.confirm = true
          user.save
          redirect_to :root, flash: { success: t('enable') }
        when 'getout'
          user.confirm = false
          user.save
          redirect_to :root, flash: { success: t('disable') }
        end
      end
    end
  end
end

