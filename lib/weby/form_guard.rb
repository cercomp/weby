require 'openssl'

module Weby
  class FormGuard
    MAX_EMAIL_LENGTH = 254
    SINGLE_EMAIL_REGEX = /\A[a-zA-Z0-9.!#$%&'*+\/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+\z/
    DEFAULT_MIN_SUBMIT_SECONDS = 3
    DEFAULT_MAX_FORM_AGE_SECONDS = 6 * 3600
    DEFAULT_FEEDBACK_LIMIT = 3
    DEFAULT_FEEDBACK_WINDOW = 600
    DEFAULT_NEWSLETTER_LIMIT = 3
    DEFAULT_NEWSLETTER_WINDOW = 600
    DEFAULT_CAPTCHA_LIMIT = 30
    DEFAULT_CAPTCHA_WINDOW = 60

    class << self
      def valid_single_email?(value)
        return false if value.nil?

        str = value.to_s.strip
        return false if str.empty? || str.length > MAX_EMAIL_LENGTH
        return false if str.match?(/[\r\n,;\s<>]/)

        SINGLE_EMAIL_REGEX.match?(str)
      end

      def sanitize_header(value, max_length: 200)
        str = value.to_s.gsub(/[\r\n\x00-\x1f\x7f]+/, ' ').gsub(/\s+/, ' ').strip
        max_length && max_length > 0 ? str[0, max_length] : str
      end

      def sanitize_email_list(raw)
        items = raw.is_a?(Array) ? raw : raw.to_s.split(/[\s,;]+/)
        items.map { |e| e.to_s.strip }.select { |e| valid_single_email?(e) }.uniq
      end

      def honeypot_triggered?(params = {}, field = :website_url)
        return false unless params

        params[field].to_s.strip.present?
      end

      def bot_request?(request)
        return true if request.nil?

        ua = request.user_agent.to_s.strip
        ua.blank? || Weby::Bots.is_a_bot?(ua)
      end

      def signed_form_token(scope:, issued_at: Time.current.to_i)
        ts = issued_at.to_i.to_s
        sig = hmac_for(scope, ts)
        "#{ts}.#{sig}"
      end

      def submitted_too_fast?(token, scope:, min_seconds: nil, max_age: DEFAULT_MAX_FORM_AGE_SECONDS, now: Time.current.to_i)
        min = min_seconds.nil? ? env_int('WEBY_FORM_MIN_SUBMIT_SECONDS', DEFAULT_MIN_SUBMIT_SECONDS) : min_seconds.to_i
        return false if min <= 0

        raw = token.to_s.strip
        ts_str, sig = raw.split('.', 2)
        return true if ts_str.blank? || sig.blank? || !ts_str.match?(/\A\d+\z/)

        expected = hmac_for(scope, ts_str)
        return true unless sig.bytesize == expected.bytesize && ActiveSupport::SecurityUtils.secure_compare(sig, expected)

        elapsed = now.to_i - ts_str.to_i
        elapsed < min || elapsed > max_age.to_i
      end

      def rate_limited?(scope:, identifier:, limit:, window_seconds:)
        return false if limit.to_i <= 0 || window_seconds.to_i <= 0

        key = "weby:rate_limit:#{scope}:#{identifier}"
        count = increment_counter(key, window_seconds.to_i)
        count > limit.to_i
      rescue StandardError => e
        Rails.logger.warn("[Weby::FormGuard] Rate limit check failed for #{scope}: #{e.class}: #{e.message}") if defined?(Rails) && Rails.logger
        false
      end

      def consume_captcha!(params)
        key = params[:captcha_key].to_s.strip
        return if key.blank?

        SimpleCaptcha::SimpleCaptchaData.where(key: key).delete_all if defined?(SimpleCaptcha::SimpleCaptchaData)
      rescue StandardError => e
        Rails.logger.warn("[Weby::FormGuard] Failed to consume captcha key: #{e.class}: #{e.message}") if defined?(Rails) && Rails.logger
      end

      def feedback_rate_limit
        env_int('WEBY_FEEDBACK_RATE_LIMIT', DEFAULT_FEEDBACK_LIMIT)
      end

      def feedback_rate_window
        env_int('WEBY_FEEDBACK_RATE_WINDOW', DEFAULT_FEEDBACK_WINDOW)
      end

      def newsletter_rate_limit
        env_int('WEBY_NEWSLETTER_RATE_LIMIT', DEFAULT_NEWSLETTER_LIMIT)
      end

      def newsletter_rate_window
        env_int('WEBY_NEWSLETTER_RATE_WINDOW', DEFAULT_NEWSLETTER_WINDOW)
      end

      def captcha_rate_limit
        env_int('WEBY_CAPTCHA_RATE_LIMIT', DEFAULT_CAPTCHA_LIMIT)
      end

      def captcha_rate_window
        env_int('WEBY_CAPTCHA_RATE_WINDOW', DEFAULT_CAPTCHA_WINDOW)
      end

      private

      def env_int(name, default)
        raw = ENV[name]
        return default if raw.nil? || raw.strip.empty?

        raw.to_i
      end

      def signing_secret
        secret = (Rails.application.secret_key_base if defined?(Rails) && Rails.application.respond_to?(:secret_key_base))
        secret.presence || ENV['SECRET_KEY_BASE'].presence || 'weby-form-guard-fallback'
      end

      def hmac_for(scope, ts_str)
        OpenSSL::HMAC.hexdigest('SHA256', signing_secret, "#{scope}:#{ts_str}")
      end

      def increment_counter(key, window_seconds)
        if defined?(Weby) && Weby.respond_to?(:redis) && Weby.redis
          count = Weby.redis.incr(key)
          Weby.redis.expire(key, window_seconds) if count == 1
          return count
        end

        if defined?(Rails) && Rails.cache
          current = Rails.cache.read(key).to_i + 1
          Rails.cache.write(key, current, expires_in: window_seconds)
          return current
        end

        0
      end
    end
  end
end
