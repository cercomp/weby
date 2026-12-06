# frozen_string_literal: true

module Weby
  # Sanitizes dynamic ORDER BY column and direction inputs against explicit
  # per-entity whitelists, returning an Arel.sql node safe for ActiveRecord#order.
  module SortSanitizer
    ALLOWED_DIRECTIONS = %w[asc desc].freeze

    def self.sanitize(column, direction, allowed:, default_column:, default_direction: 'desc')
      safe_col = sanitize_column(column, allowed: allowed, default: default_column)
      safe_dir = sanitize_direction(direction, default: default_direction)
      Arel.sql("#{safe_col} #{safe_dir}")
    end

    def self.sanitize_column(column, allowed:, default:)
      candidate = column.to_s.strip
      allowed.include?(candidate) ? candidate : default
    end

    def self.sanitize_direction(direction, default: 'desc')
      candidate = direction.to_s.strip.downcase
      ALLOWED_DIRECTIONS.include?(candidate) ? candidate : default
    end
  end
end
