module Weby
  # Shared helpers for Searchkick / Elasticsearch 8+ query construction and fallback.
  module ElasticQueryHelper
    SUPPORTED_LOCALES = %w[ptbr en es fr].freeze
    DEFAULT_PER_PAGE = 25
    MAX_PER_PAGE = 100

    def self.search_locale
      raw = I18n.locale.to_s.downcase.tr('-', '')
      SUPPORTED_LOCALES.include?(raw) ? raw : 'ptbr'
    end

    def self.normalize_pagination(opts = {}, default_per_page = DEFAULT_PER_PAGE, max_per_page = MAX_PER_PAGE)
      opts = opts || {}
      page = opts[:page].to_i
      page = 1 if page <= 0

      raw_per_page = opts[:per_page].to_i
      per_page = raw_per_page.positive? ? raw_per_page : default_per_page
      cap = max_per_page.to_i
      per_page = [per_page, cap].min if cap.positive?

      [page, per_page]
    end

    def self.sort_clause(opts, permitted_sort)
      sort_key = opts[:sort]&.to_sym
      return nil unless sort_key && permitted_sort.key?(sort_key)

      direction = %w[asc desc].include?(opts[:sort_direction].to_s.downcase) ? opts[:sort_direction].to_s.downcase : 'desc'
      sort_field = permitted_sort[sort_key]
      sort_spec = sort_field == 'id' ? { order: direction, unmapped_type: 'long' } : direction
      [{ sort_field => sort_spec }]
    end

    def self.execute_search(model_klass, search_opts)
      kwargs = search_opts.symbolize_keys
      model_klass.search(**kwargs)
    rescue Searchkick::InvalidQueryError => e
      body = kwargs[:body]
      raise unless body.is_a?(Hash) && body.key?(:sort)

      Rails.logger.warn("[ElasticQueryHelper] Retrying #{model_klass.name} search without sort after InvalidQueryError: #{e.message}")
      retry_opts = kwargs.merge(body: body.except(:sort))
      model_klass.search(**retry_opts)
    end

    def self.with_db_fallback(context_label)
      yield
    rescue StandardError => e
      raise unless fallback_error?(e)

      Rails.logger.warn("[ElasticQueryHelper] Falling back to DB for #{context_label} after #{e.class}: #{e.message}")
      nil
    end

    def self.fallback_error?(error)
      return true if defined?(Searchkick::Error) && error.is_a?(Searchkick::Error)
      return true if defined?(Elasticsearch::Transport::Transport::Error) && error.is_a?(Elasticsearch::Transport::Transport::Error)
      return true if defined?(Faraday::Error) && error.is_a?(Faraday::Error)

      error.is_a?(Timeout::Error) || error.is_a?(SocketError) || error.is_a?(Errno::ECONNREFUSED)
    end
  end
end
