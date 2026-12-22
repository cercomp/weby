# frozen_string_literal: true

module Weby
  # Sanitizes role permission hashes submitted via admin forms against the
  # configured Weby::Rights allowlist, discarding any non-identifier values
  # (such as Ruby interpolation payloads like "#{...}").
  class RolePermissionsSanitizer
    SAFE_ACTION_PATTERN = /\A[a-z0-9_]+\z/i

    def self.sanitize(raw_permissions, allowed_rights = nil)
      return {} unless raw_permissions.respond_to?(:to_unsafe_h) || raw_permissions.is_a?(Hash)

      source = raw_permissions.respond_to?(:to_unsafe_h) ? raw_permissions.to_unsafe_h : raw_permissions
      allowlist = build_allowlist(allowed_rights)
      sanitized = {}

      source.each do |controller, actions|
        ctrl_key = controller.to_s
        next unless ctrl_key.match?(/\A[a-z0-9_\/]+\z/i)
        next if allowlist && !allowlist.key?(ctrl_key)

        allowed_actions = allowlist ? allowlist[ctrl_key] : nil
        clean_actions = Array(actions).map(&:to_s).select do |action|
          action.match?(SAFE_ACTION_PATTERN) && (allowed_actions.nil? || allowed_actions.include?(action))
        end.uniq

        sanitized[ctrl_key] = clean_actions unless clean_actions.empty?
      end

      sanitized
    end

    def self.build_allowlist(allowed_rights)
      return nil if allowed_rights.nil?

      map = {}
      entries = allowed_rights.is_a?(Hash) ? allowed_rights : Array(allowed_rights)

      entries.each do |ctrl, rights|
        ctrl_key = ctrl.to_s
        actions = []
        if rights.is_a?(Hash)
          rights.each_value do |meta|
            next unless meta.is_a?(Hash)

            raw_action = meta['action'] || meta[:action]
            actions.concat(raw_action.to_s.split(/\s+/))
          end
        end
        map[ctrl_key] = actions.reject(&:empty?).uniq
      end

      map
    end
  end
end
