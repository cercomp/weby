# frozen_string_literal: true

require 'pagy'
require 'pagy/extras/limit'
require 'pagy/extras/overflow'

# Global Pagy defaults (preserves the mandatory max_per_page = 100 guardrail)
Pagy::DEFAULT[:limit] = 25
Pagy::DEFAULT[:limit_max] = 100
Pagy::DEFAULT[:overflow] = :empty_page
Pagy::DEFAULT[:size] = 7

module Weby
  module Pagination
    DEFAULT_PER_PAGE = 25
    MAX_PER_PAGE = 100

    module_function

    def clamp_per_page(value, default: DEFAULT_PER_PAGE, max: MAX_PER_PAGE)
      raw = value.to_i
      limit = raw.positive? ? raw : default.to_i
      [limit, max.to_i].min
    end

    def clamp_page(value)
      page = value.to_i
      page.positive? ? page : 1
    end

    # Wraps an already-sliced or full Array with a Pagy-backed pagination interface.
    # Preserves .page(n).per(limit), total_count, offset_value, limit_value,
    # current_page, total_pages, num_pages, first_page?, last_page? and #pagy.
    def paginate_array(items, total_count: nil)
      ArrayCollection.new(items, total_count: total_count)
    end

    def build_pagy(count:, page:, limit:, size: Pagy::DEFAULT[:size])
      safe_count = [count.to_i, 0].max
      safe_limit = clamp_per_page(limit)
      safe_page = clamp_page(page)
      Pagy.new(count: safe_count, page: safe_page, limit: safe_limit, size: size, overflow: :empty_page)
    end

    class ArrayCollection < Array
      attr_reader :pagy_page_value, :pagy_limit_value

      def initialize(items, total_count: nil, page: 1, limit: DEFAULT_PER_PAGE)
        super(Array(items))
        @explicit_total_count = total_count
        @pagy_page_value = Pagination.clamp_page(page)
        @pagy_limit_value = Pagination.clamp_per_page(limit)
        @pagy = nil
      end

      def page(num)
        self.class.new(
          self,
          total_count: @explicit_total_count,
          page: num,
          limit: @pagy_limit_value
        )
      end

      def per(num)
        self.class.new(
          self,
          total_count: @explicit_total_count,
          page: @pagy_page_value,
          limit: num
        )
      end

      def pagy
        @pagy ||= Pagination.build_pagy(
          count: total_count,
          page: @pagy_page_value,
          limit: @pagy_limit_value
        )
      end

      def total_count
        @explicit_total_count.nil? ? length : @explicit_total_count.to_i
      end

      def limit_value
        @pagy_limit_value
      end

      def offset_value
        (@pagy_page_value - 1) * @pagy_limit_value
      end

      def current_page
        @pagy_page_value
      end

      def total_pages
        return 0 if total_count.zero?

        (total_count.to_f / @pagy_limit_value).ceil
      end
      alias num_pages total_pages

      def first_page?
        current_page <= 1
      end

      def last_page?
        total_pages.zero? || current_page >= total_pages
      end

      def out_of_range?
        current_page > total_pages
      end

      def next_page
        last_page? ? nil : current_page + 1
      end

      def prev_page
        first_page? ? nil : current_page - 1
      end
    end

    module ActiveRecordExtension
      def page(num = nil)
        rel = spawn
        page_num = Pagination.clamp_page(num)
        limit_num = rel.instance_variable_get(:@pagy_limit_value) ||
                    rel.limit_value ||
                    Pagination::DEFAULT_PER_PAGE
        limit_num = Pagination.clamp_per_page(limit_num)

        rel.instance_variable_set(:@pagy_page_value, page_num)
        rel.instance_variable_set(:@pagy_limit_value, limit_num)
        rel.instance_variable_set(:@pagy_object, nil)
        rel.limit(limit_num).offset((page_num - 1) * limit_num)
      end

      def per(num)
        rel = spawn
        page_num = rel.instance_variable_get(:@pagy_page_value) || 1
        limit_num = Pagination.clamp_per_page(num)

        rel.instance_variable_set(:@pagy_page_value, page_num)
        rel.instance_variable_set(:@pagy_limit_value, limit_num)
        rel.instance_variable_set(:@pagy_object, nil)
        rel.limit(limit_num).offset((page_num - 1) * limit_num)
      end

      def pagy
        @pagy_object ||= Pagination.build_pagy(
          count: total_count,
          page: current_page,
          limit: limit_value || Pagination::DEFAULT_PER_PAGE
        )
      end

      def current_page
        return @pagy_page_value if @pagy_page_value

        lim = limit_value.to_i
        lim.positive? ? (offset_value.to_i / lim) + 1 : 1
      end

      def total_count(column_name = :all, _options = nil)
        @pagy_total_count ||= begin
          c = except(:offset, :limit, :order)
          c = c.except(:includes) unless references_eager_loaded_tables?
          result = c.count(column_name)
          result.is_a?(Hash) ? result.size : result.to_i
        end
      end

      def total_pages
        lim = (limit_value || Pagination::DEFAULT_PER_PAGE).to_i
        return 0 if total_count.zero? || lim <= 0

        (total_count.to_f / lim).ceil
      end
      alias num_pages total_pages

      def first_page?
        current_page <= 1
      end

      def last_page?
        total_pages.zero? || current_page >= total_pages
      end

      def out_of_range?
        current_page > total_pages
      end

      def next_page
        last_page? ? nil : current_page + 1
      end

      def prev_page
        first_page? ? nil : current_page - 1
      end
    end
  end
end

if defined?(ActiveSupport)
  ActiveSupport.on_load(:active_record) do
    ActiveRecord::Relation.include(Weby::Pagination::ActiveRecordExtension)
  end
end
