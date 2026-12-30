# frozen_string_literal: true

class Sites::Admin::ApisController < ApplicationController
  before_action :require_user
  before_action :global_or_local_admin

  def index
    @is_site_scope = true
    @apis_index_path = site_admin_apis_path
    @apps_create_path = create_app_site_admin_apis_path
    @can_manage_global_apps = current_user.is_admin?
    @active_tab = params[:tab].to_s == 'apps' ? 'apps' : 'endpoints'

    @search = params[:search].to_s.strip
    @category = params[:category].to_s.strip
    @scope = 'Subdomínio'
    @auth = params[:auth].to_s.strip
    @http_method = params[:http_method].to_s.strip

    site_id = current_site&.id
    @all_endpoints = interpolate_site_id(Weby::APICatalog.filter(scope: 'Subdomínio'), site_id)
    @categories = @all_endpoints.map { |e| e[:category] }.uniq
    @scopes = ['Subdomínio']
    @auth_types = @all_endpoints.map { |e| e[:auth] }.uniq
    @http_methods = Weby::APICatalog.http_methods
    @counts_by_category = @categories.each_with_object({}) { |cat, h| h[cat] = 0 }
    @all_endpoints.each { |e| @counts_by_category[e[:category]] = @counts_by_category[e[:category]].to_i + 1 }

    @endpoints = interpolate_site_id(
      Weby::APICatalog.filter(
        search: @search,
        category: @category,
        scope: 'Subdomínio',
        auth: @auth,
        method: @http_method
      ),
      site_id
    )

    respond_to do |format|
      format.html do
        @grouped_endpoints = @endpoints.group_by { |e| e[:category] }

        @total_count = @all_endpoints.size
        @rest_v1_count = 0
        @shortener_count = @counts_by_category['Encurtador de URLs'].to_i
        @uploads_count = @counts_by_category['Uploads & Mídia'].to_i
        @internal_count = @counts_by_category['Internas & Engines'].to_i

        @swagger_exists = false
        @apps = safe_site_apps_list(site_id)
        @apps_count = @apps.size
        @new_app = App.new(active: true, all_sites: false, permissions: [], allowed_site_ids: [site_id].compact)
        @sites_list = []
        @sites_by_id = current_site ? { current_site.id => current_site } : {}
        @global_permissions = App.global_permissions
        @site_permissions = App.site_permissions
        @short_urls_count = safe_site_short_urls_count

        render 'admin/apis/index'
      end

      format.json do
        slug = current_site&.name.to_s.parameterize.presence || 'site'
        filename = "weby-apis-#{slug}-#{Time.zone.today.strftime('%Y%m%d')}.json"
        payload = Weby::APICatalog.to_json_payload(@endpoints)
        send_data JSON.pretty_generate(payload),
                  filename: filename,
                  type: 'application/json; charset=utf-8',
                  disposition: 'attachment'
      end

      format.csv do
        slug = current_site&.name.to_s.parameterize.presence || 'site'
        filename = "weby-apis-#{slug}-#{Time.zone.today.strftime('%Y%m%d')}.csv"
        csv_data = "\uFEFF#{Weby::APICatalog.to_csv(@endpoints)}"
        send_data csv_data,
                  filename: filename,
                  type: 'text/csv; charset=utf-8',
                  disposition: 'attachment'
      end
    end
  end

  def create_app
    app = App.new(local_app_params)
    app.all_sites = false
    app.allowed_site_ids = [current_site.id]
    app.created_site_id = current_site.id if app.respond_to?(:created_site_id=)

    if app.save
      record_activity('created_app', app)
      flash[:success] = "App local \"#{app.name}\" criado para #{current_site.title} (#{app.permissions_list.size} permissão(ões))."
    else
      flash[:error] = "Não foi possível criar o App local: #{app.errors.full_messages.to_sentence}."
    end
    redirect_to site_admin_apis_path(tab: 'apps')
  end

  def update_app
    app = find_manageable_app
    return unless app

    attrs = local_app_params
    if app.site_owned?(current_site.id)
      attrs[:all_sites] = false
      attrs[:allowed_site_ids] = [current_site.id]
    elsif current_user.is_admin?
      # Global admin editing a global/shared app from site panel preserves site scope and global perms
      global_kept = app.permissions_list & App::GLOBAL_PERMISSION_KEYS
      attrs[:permissions] = (global_kept + attrs[:permissions]).uniq
    end

    if app.update(attrs)
      record_activity('updated_app', app)
      flash[:success] = "Permissões do App \"#{app.name}\" atualizadas."
    else
      flash[:error] = "Não foi possível atualizar o App \"#{app.name}\": #{app.errors.full_messages.to_sentence}."
    end
    redirect_to site_admin_apis_path(tab: 'apps')
  end

  def toggle_app
    app = find_manageable_app
    return unless app

    new_state = !app.active_for_api?
    if app.update(active: new_state)
      record_activity('updated_app', app)
      flash[:success] = "App \"#{app.name}\" #{new_state ? 'ativado' : 'desativado'} com sucesso."
    else
      flash[:error] = "Não foi possível alterar o status de \"#{app.name}\"."
    end
    redirect_to site_admin_apis_path(tab: 'apps')
  end

  def regenerate_app_token
    app = find_manageable_app
    return unless app

    if app.regenerate_api_token
      record_activity('updated_app', app)
      flash[:success] = "Novo token gerado para o App \"#{app.name}\"."
    else
      flash[:error] = "Não foi possível regenerar o token de \"#{app.name}\"."
    end
    redirect_to site_admin_apis_path(tab: 'apps')
  end

  def destroy_app
    app = find_manageable_app
    return unless app

    name = app.name
    if app.destroy
      record_activity('destroyed_app', app)
      flash[:success] = "App \"#{name}\" removido com sucesso."
    else
      flash[:warning] = "Não foi possível remover o App \"#{name}\"."
    end
    redirect_to site_admin_apis_path(tab: 'apps')
  end

  private

  def find_manageable_app
    app = App.find(params[:app_id])
    unless current_user.is_admin? || app.site_owned?(current_site.id)
      flash[:error] = 'Apps globais ou compartilhados só podem ser alterados pelo Administrador Global.'
      redirect_to site_admin_apis_path(tab: 'apps')
      return nil
    end
    app
  rescue ActiveRecord::RecordNotFound
    flash[:error] = 'App não encontrado.'
    redirect_to site_admin_apis_path(tab: 'apps')
    nil
  end

  def local_app_params
    raw = params.require(:app).permit(:name, :code, :active, permissions: [])
    raw[:permissions] = App.sanitize_permissions(raw[:permissions], scope: 'site')
    raw[:permissions] = [] unless params[:app].key?(:permissions)
    raw
  end

  def interpolate_site_id(endpoints, site_id)
    return endpoints if site_id.blank?

    endpoints.map do |entry|
      path = entry[:path].to_s
      if path.include?(':site_id')
        entry.merge(path: path.gsub(':site_id', site_id.to_s))
      else
        entry
      end
    end
  end

  def safe_site_apps_list(site_id)
    return [] unless site_id.present? && App.respond_to?(:table_exists?) && App.table_exists?

    App.order(:name).select { |app| app.visible_to_site?(site_id) }
  rescue StandardError
    []
  end

  def safe_site_short_urls_count
    return 0 unless current_site && current_site.respond_to?(:short_urls)

    current_site.short_urls.count
  rescue StandardError
    0
  end
end
