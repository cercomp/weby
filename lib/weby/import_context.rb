# frozen_string_literal: true

module Weby
  # Request-scoped mapping context for site backup imports, replacing the
  # thread-unsafe Import::Application::CONVAR class-level global hash.
  class ImportContext
    attr_reader :repositories, :menus, :news, :banners

    def initialize
      @repositories = {}
      @menus = {}
      @news = {}
      @banners = {}
    end

    def register_repository(old_id, new_id)
      return if old_id.nil? || new_id.nil?

      @repositories[old_id.to_s] ||= new_id.to_s
    end

    def resolve_repository(old_id)
      return nil if old_id.nil?

      @repositories[old_id.to_s]
    end

    def register_menu(old_id, new_id)
      return if old_id.nil? || new_id.nil?

      @menus[old_id.to_s] ||= new_id.to_s
    end

    def resolve_menu(old_id)
      return nil if old_id.nil?

      @menus[old_id.to_s]
    end

    def register_news(old_id, new_id)
      return if old_id.nil? || new_id.nil?

      @news[old_id.to_s] ||= new_id.to_s
    end

    def resolve_news(old_id)
      return nil if old_id.nil?

      @news[old_id.to_s]
    end

    def register_banner(old_id, new_id)
      return if old_id.nil? || new_id.nil?

      @banners[old_id.to_s] ||= new_id.to_s
    end

    def resolve_banner(old_id)
      return nil if old_id.nil?

      @banners[old_id.to_s]
    end
  end
end
