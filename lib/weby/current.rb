# frozen_string_literal: true

module Weby
  # Per-request/per-thread isolated state backed by ActiveSupport::CurrentAttributes
  # (auto-reset on every Rack request via ActionDispatch::Executor).
  class Current < ActiveSupport::CurrentAttributes
    attribute :site_domain
    attribute :request_cache

    def request_cache
      super || (self.request_cache = {})
    end
  end
end
