# frozen_string_literal: true

class App < ApplicationRecord
  API_PERMISSIONS = [
    # Escopo Global
    { key: 'sites:index', scope: 'global', group: 'Sites', method: 'GET', path: '/api/v1/sites', label: 'Listar sites' },
    { key: 'sites:show', scope: 'global', group: 'Sites', method: 'GET', path: '/api/v1/sites/:id', label: 'Detalhar site' },
    { key: 'sites:create', scope: 'global', group: 'Sites', method: 'POST', path: '/api/v1/sites', label: 'Criar site' },
    { key: 'sites:update', scope: 'global', group: 'Sites', method: 'PATCH/PUT', path: '/api/v1/sites/:id', label: 'Atualizar site' },
    { key: 'sites:destroy', scope: 'global', group: 'Sites', method: 'DELETE', path: '/api/v1/sites/:id', label: 'Remover site' },
    { key: 'components:index', scope: 'global', group: 'Componentes', method: 'GET', path: '/api/v1/components', label: 'Listar componentes' },
    { key: 'components:update', scope: 'global', group: 'Componentes', method: 'PATCH/PUT', path: '/api/v1/components/:id', label: 'Publicar/ocultar componente' },
    { key: 'users:find', scope: 'global', group: 'Usuários', method: 'GET', path: '/api/v1/users/find', label: 'Buscar usuário' },
    { key: 'locales:index', scope: 'global', group: 'Configuração', method: 'GET', path: '/api/v1/locales', label: 'Listar idiomas' },
    { key: 'themes:index', scope: 'global', group: 'Configuração', method: 'GET', path: '/api/v1/themes', label: 'Listar temas públicos' },
    { key: 'groupings:index', scope: 'global', group: 'Configuração', method: 'GET', path: '/api/v1/groupings', label: 'Listar agrupamentos' },

    # Escopo Local (por site)
    { key: 'pages:create', scope: 'site', group: 'Páginas', method: 'POST', path: '/api/v1/:site_id/pages', label: 'Criar página' },
    { key: 'pages:update', scope: 'site', group: 'Páginas', method: 'PATCH/PUT', path: '/api/v1/:site_id/pages/:id', label: 'Atualizar página' },
    { key: 'news:create', scope: 'site', group: 'Notícias', method: 'POST', path: '/api/v1/:site_id/news', label: 'Criar notícia' },
    { key: 'news:update', scope: 'site', group: 'Notícias', method: 'PATCH/PUT', path: '/api/v1/:site_id/news/:id', label: 'Atualizar notícia' },
    { key: 'events:create', scope: 'site', group: 'Eventos', method: 'POST', path: '/api/v1/:site_id/events', label: 'Criar evento' },
    { key: 'events:update', scope: 'site', group: 'Eventos', method: 'PATCH/PUT', path: '/api/v1/:site_id/events/:id', label: 'Atualizar evento' },
    { key: 'banners:create', scope: 'site', group: 'Banners', method: 'POST', path: '/api/v1/:site_id/banners', label: 'Criar banner' },
    { key: 'banners:update', scope: 'site', group: 'Banners', method: 'PATCH/PUT', path: '/api/v1/:site_id/banners/:id', label: 'Atualizar banner' },
    { key: 'menu_items:create', scope: 'site', group: 'Menus', method: 'POST', path: '/api/v1/:site_id/menu_items', label: 'Criar item de menu' },
    { key: 'menu_items:update', scope: 'site', group: 'Menus', method: 'PATCH/PUT', path: '/api/v1/:site_id/menu_items/:id', label: 'Atualizar item de menu' }
  ].freeze

  GLOBAL_PERMISSION_KEYS = API_PERMISSIONS.select { |p| p[:scope] == 'global' }.map { |p| p[:key] }.freeze
  SITE_PERMISSION_KEYS = API_PERMISSIONS.select { |p| p[:scope] == 'site' }.map { |p| p[:key] }.freeze
  ALL_PERMISSION_KEYS = API_PERMISSIONS.map { |p| p[:key] }.freeze
  PERMISSION_SCOPE_BY_KEY = API_PERMISSIONS.each_with_object({}) { |p, h| h[p[:key]] = p[:scope] }.freeze

  validates :name, :code, presence: true

  has_secure_token :api_token

  before_validation :normalize_permissions_and_sites

  scope :name_like, ->(text) {
    if text.present?
      where('LOWER(name) like LOWER(:text) OR
            LOWER(code) like LOWER(:text)', text: "%#{text}%")
    end
  }

  def self.global_permissions
    API_PERMISSIONS.select { |p| p[:scope] == 'global' }
  end

  def self.site_permissions
    API_PERMISSIONS.select { |p| p[:scope] == 'site' }
  end

  def self.sanitize_permissions(list, scope: nil)
    allowed = case scope
              when 'global' then GLOBAL_PERMISSION_KEYS
              when 'site' then SITE_PERMISSION_KEYS
              else ALL_PERMISSION_KEYS
              end

    Array(list).map { |p| p.to_s.strip }.select { |p| allowed.include?(p) }.uniq
  end

  def self.sanitize_site_ids(list)
    Array(list).map(&:to_s).map(&:strip).reject(&:empty?).map(&:to_i).select(&:positive?).uniq
  end

  def permissions_list
    return [] unless respond_to?(:permissions)

    Array(permissions).map(&:to_s).select { |p| ALL_PERMISSION_KEYS.include?(p) }.uniq
  end

  def allowed_site_ids_list
    return [] unless respond_to?(:allowed_site_ids)

    self.class.sanitize_site_ids(allowed_site_ids)
  end

  def has_global_permissions?
    (permissions_list & GLOBAL_PERMISSION_KEYS).any?
  end

  def has_site_permissions?
    (permissions_list & SITE_PERMISSION_KEYS).any?
  end

  def active_for_api?
    return true unless respond_to?(:active)

    active != false
  end

  def allowed_for?(permission_key, site_id: nil)
    return false unless active_for_api?

    key = permission_key.to_s
    return false unless permissions_list.include?(key)

    return true unless PERMISSION_SCOPE_BY_KEY[key] == 'site'
    return true if respond_to?(:all_sites) && all_sites == true

    target_site_id = site_id.to_i
    return false unless target_site_id.positive?

    allowed_site_ids_list.include?(target_site_id)
  end

  def visible_to_site?(site_id)
    sid = site_id.to_i
    return false unless sid.positive?

    (respond_to?(:all_sites) && all_sites == true) || allowed_site_ids_list.include?(sid) || (respond_to?(:created_site_id) && created_site_id.to_i == sid)
  end

  def site_owned?(site_id)
    sid = site_id.to_i
    return false unless sid.positive?
    return false if respond_to?(:all_sites) && all_sites == true
    return false if has_global_permissions?

    if respond_to?(:created_site_id) && created_site_id.to_i.positive?
      created_site_id.to_i == sid && (allowed_site_ids_list - [sid]).empty?
    else
      allowed_site_ids_list == [sid]
    end
  end

  def permission_labels
    index = API_PERMISSIONS.index_by { |p| p[:key] }
    permissions_list.map { |k| index[k]&.dig(:label) || k }
  end

  private

  def normalize_permissions_and_sites
    self.permissions = self.class.sanitize_permissions(permissions) if respond_to?(:permissions=)
    self.allowed_site_ids = self.class.sanitize_site_ids(allowed_site_ids) if respond_to?(:allowed_site_ids=)
    self.active = true if respond_to?(:active) && active.nil?
  end
end
