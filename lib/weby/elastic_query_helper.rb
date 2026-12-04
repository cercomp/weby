module Weby
  # Shared helpers for Searchkick / Elasticsearch 8+ query construction and fallback.
  module ElasticQueryHelper
    SUPPORTED_LOCALES = %w[ptbr en es fr].freeze

    def self.search_locale
      raw = I18n.locale.to_s.downcase.tr('-', '')
      SUPPORTED_LOCALES.include?(raw) ? raw : 'ptbr'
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
      model_klass.search(search_opts)
    rescue Searchkick::InvalidQueryError => e
      body = search_opts[:body]
      raise unless body.is_a?(Hash) && body.key?(:sort)

      Rails.logger.warn("[ElasticQueryHelper] Retrying #{model_klass.name} search without sort after InvalidQueryError: #{e.message}")
      retry_opts = search_opts.merge(body: body.except(:sort))
      model_klass.search(retry_opts)
    end
  end
end
