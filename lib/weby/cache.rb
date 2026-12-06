module Weby
  class Cache
    def self.global
      @gitems ||= {}
    end

    def self.request
      Weby::Current.request_cache
    end
  end
end
