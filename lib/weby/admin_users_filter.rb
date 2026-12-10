# frozen_string_literal: true

module Weby
  class AdminUsersFilter
    ALLOWED_SORT_COLUMNS = %w[
      id
      first_name
      email
      confirmed_at
      is_admin
      current_sign_in_at
      created_at
    ].freeze

    ALLOWED_DIRECTIONS = %w[asc desc].freeze
    ALLOWED_TOGGLE_FIELDS = %w[confirmed_at is_admin].freeze
    FILTER_PARAM_KEYS = %i[search role_filter status_filter auth_filter site_id last_access_filter].freeze

    def self.apply(relation, params = {})
      new(params).apply(relation)
    end

    def self.apply_sort(relation, sort:, direction:)
      col = sanitize_sort_column(sort)
      dir = sanitize_direction(direction)

      if col == 'current_sign_in_at'
        order_sql = Arel.sql(
          "CASE WHEN COALESCE(users.current_sign_in_at, users.last_sign_in_at) IS NULL THEN 1 ELSE 0 END ASC, " \
          "COALESCE(users.current_sign_in_at, users.last_sign_in_at) #{dir.upcase}, users.id DESC"
        )
        relation.order(order_sql)
      else
        relation.order(Arel.sql("users.#{col} #{dir.upcase}, users.id ASC"))
      end
    end

    def self.sanitize_sort_column(column)
      col = column.to_s
      ALLOWED_SORT_COLUMNS.include?(col) ? col : 'id'
    end

    def self.sanitize_direction(direction)
      dir = direction.to_s.downcase
      ALLOWED_DIRECTIONS.include?(dir) ? dir : 'asc'
    end

    def self.summary_counts(relation)
      row = relation.pick(
        Arel.sql('COUNT(*)'),
        Arel.sql('SUM(CASE WHEN users.is_admin = TRUE THEN 1 ELSE 0 END)'),
        Arel.sql('SUM(CASE WHEN users.confirmed_at IS NOT NULL THEN 1 ELSE 0 END)'),
        Arel.sql('SUM(CASE WHEN users.confirmed_at IS NULL THEN 1 ELSE 0 END)'),
        Arel.sql('SUM(CASE WHEN users.locked_at IS NOT NULL THEN 1 ELSE 0 END)')
      ) || [0, 0, 0, 0, 0]

      {
        total: row[0].to_i,
        admins: row[1].to_i,
        active: row[2].to_i,
        inactive: row[3].to_i,
        locked: row[4].to_i
      }
    end

    def self.active_filters?(params)
      return false unless params

      FILTER_PARAM_KEYS.any? { |key| params[key].to_s.strip.present? }
    end

    def self.can_toggle?(target_user:, current_user:, field:)
      field_str = field.to_s
      return false if target_user.nil? || !ALLOWED_TOGGLE_FIELDS.include?(field_str)
      return false if field_str == 'is_admin' && current_user && target_user.id == current_user.id

      true
    end

    def initialize(params = {})
      @params = params || {}
    end

    def apply(relation)
      rel = relation
      rel = apply_search(rel)
      rel = apply_role_filter(rel)
      rel = apply_status_filter(rel)
      rel = apply_auth_filter(rel)
      rel = apply_site_filter(rel)
      apply_last_access_filter(rel)
    end

    private

    def param(key)
      (@params[key] || @params[key.to_s]).to_s.strip
    end

    def apply_search(rel)
      term = param(:search)
      return rel if term.empty?

      rel.where(
        "LOWER(users.login) LIKE LOWER(:text) OR " \
        "LOWER(users.first_name) LIKE LOWER(:text) OR " \
        "LOWER(users.last_name) LIKE LOWER(:text) OR " \
        "LOWER(COALESCE(users.first_name, '') || ' ' || COALESCE(users.last_name, '')) LIKE LOWER(:text) OR " \
        "LOWER(users.email) LIKE LOWER(:text)",
        text: "%#{term}%"
      )
    end

    def apply_role_filter(rel)
      case param(:role_filter)
      when 'admin'
        rel.where(is_admin: true)
      when 'global_role'
        rel.where(
          'EXISTS (SELECT 1 FROM roles_users ru INNER JOIN roles r ON r.id = ru.role_id ' \
          'WHERE ru.user_id = users.id AND r.site_id IS NULL)'
        )
      when 'site_role'
        rel.where(
          'EXISTS (SELECT 1 FROM roles_users ru INNER JOIN roles r ON r.id = ru.role_id ' \
          'WHERE ru.user_id = users.id AND r.site_id IS NOT NULL)'
        )
      when 'no_role'
        rel.where(is_admin: false).where(
          'NOT EXISTS (SELECT 1 FROM roles_users ru WHERE ru.user_id = users.id)'
        )
      else
        rel
      end
    end

    def apply_status_filter(rel)
      case param(:status_filter)
      when 'active'
        rel.where.not(confirmed_at: nil)
      when 'inactive'
        rel.where(confirmed_at: nil)
      when 'locked'
        rel.where.not(locked_at: nil)
      else
        rel
      end
    end

    def apply_auth_filter(rel)
      case param(:auth_filter)
      when 'ldap', 'shibboleth'
        rel.where(
          'EXISTS (SELECT 1 FROM auth_sources a WHERE a.user_id = users.id AND a.source_type = ?)',
          param(:auth_filter)
        )
      when 'local'
        rel.where('NOT EXISTS (SELECT 1 FROM auth_sources a WHERE a.user_id = users.id)')
      else
        rel
      end
    end

    def apply_site_filter(rel)
      raw_site_id = param(:site_id)
      return rel unless raw_site_id.match?(/\A\d+\z/)

      rel.where(
        'EXISTS (SELECT 1 FROM roles_users ru INNER JOIN roles r ON r.id = ru.role_id ' \
        'WHERE ru.user_id = users.id AND r.site_id = ?)',
        raw_site_id.to_i
      )
    end

    def apply_last_access_filter(rel)
      case param(:last_access_filter)
      when 'never'
        rel.where(current_sign_in_at: nil, last_sign_in_at: nil)
      when 'recent_30d'
        rel.where('COALESCE(users.current_sign_in_at, users.last_sign_in_at) >= ?', 30.days.ago)
      when 'inactive_90d'
        rel.where('COALESCE(users.current_sign_in_at, users.last_sign_in_at) < ?', 90.days.ago)
      else
        rel
      end
    end
  end
end
