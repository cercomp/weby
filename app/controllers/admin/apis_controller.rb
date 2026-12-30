# frozen_string_literal: true

class Admin::ApisController < Admin::BaseController
  def index
    @is_site_scope = false
    @apis_index_path = admin_apis_path
    @apps_create_path = create_app_admin_apis_path
    @can_manage_global_apps = true
    @active_tab = params[:tab].to_s == 'apps' ? 'apps' : 'endpoints'
    @search = params[:search].to_s.strip
    @category = params[:category].to_s.strip
    @scope = 'Global'
    @auth = params[:auth].to_s.strip
    @http_method = params[:http_method].to_s.strip

    @all_endpoints = Weby::APICatalog.filter(scope: 'Global')
    @categories = @all_endpoints.map { |e| e[:category] }.uniq
    @scopes = ['Global']
    @auth_types = @all_endpoints.map { |e| e[:auth] }.uniq
    @http_methods = Weby::APICatalog.http_methods
    @counts_by_category = @categories.each_with_object({}) { |cat, h| h[cat] = 0 }
    @all_endpoints.each { |e| @counts_by_category[e[:category]] = @counts_by_category[e[:category]].to_i + 1 }

    @endpoints = Weby::APICatalog.filter(
      search: @search,
      category: @category,
      scope: 'Global',
      auth: @auth,
      method: @http_method
    )

    respond_to do |format|
      format.html do
        @grouped_endpoints = @endpoints.group_by { |e| e[:category] }

        @total_count = @all_endpoints.size
        @rest_v1_count = @counts_by_category['API REST v1'].to_i
        @docs_count = @counts_by_category['Documentação'].to_i
        @internal_count = @counts_by_category['Internas & Engines'].to_i
        @shortener_count = 0
        @uploads_count = 0

        @swagger_exists = File.exist?(Rails.root.join('swagger', 'v1', 'swagger.yaml'))
        @apps = safe_apps_list
        @apps_count = @apps.size
        @new_app = App.new(active: true, all_sites: false, permissions: [], allowed_site_ids: [])
        @sites_list = safe_sites_list
        @sites_by_id = @sites_list.index_by(&:id)
        @global_permissions = App.global_permissions
        @site_permissions = App.site_permissions
        @short_urls_count = 0
      end

      format.json do
        filename = "weby-apis-catalog-#{Time.zone.today.strftime('%Y%m%d')}.json"
        payload = Weby::APICatalog.to_json_payload(@endpoints)
        send_data JSON.pretty_generate(payload),
                  filename: filename,
                  type: 'application/json; charset=utf-8',
                  disposition: 'attachment'
      end

      format.csv do
        filename = "weby-apis-catalog-#{Time.zone.today.strftime('%Y%m%d')}.csv"
        csv_data = "\uFEFF#{Weby::APICatalog.to_csv(@endpoints)}"
        send_data csv_data,
                  filename: filename,
                  type: 'text/csv; charset=utf-8',
                  disposition: 'attachment'
      end
    end
  end

  def create_app
    app = App.new(app_params)
    if app.save
      record_activity('created_app', app)
      flash[:success] = "App \"#{app.name}\" criado com sucesso e token gerado (#{app.permissions_list.size} permissão(ões))."
    else
      flash[:error] = "Não foi possível criar o App: #{app.errors.full_messages.to_sentence}."
    end
    redirect_to admin_apis_path(tab: 'apps')
  end

  def update_app
    app = App.find(params[:app_id])
    if app.update(app_params)
      record_activity('updated_app', app)
      flash[:success] = "Permissões do App \"#{app.name}\" atualizadas (#{app.permissions_list.size} permissão(ões))."
    else
      flash[:error] = "Não foi possível atualizar o App \"#{app.name}\": #{app.errors.full_messages.to_sentence}."
    end
    redirect_to admin_apis_path(tab: 'apps')
  rescue ActiveRecord::RecordNotFound
    flash[:error] = 'App não encontrado.'
    redirect_to admin_apis_path(tab: 'apps')
  end

  def toggle_app
    app = App.find(params[:app_id])
    new_state = !app.active_for_api?
    if app.update(active: new_state)
      record_activity('updated_app', app)
      flash[:success] = "App \"#{app.name}\" #{new_state ? 'ativado' : 'desativado'} com sucesso."
    else
      flash[:error] = "Não foi possível alterar o status de \"#{app.name}\"."
    end
    redirect_to admin_apis_path(tab: 'apps')
  rescue ActiveRecord::RecordNotFound
    flash[:error] = 'App não encontrado.'
    redirect_to admin_apis_path(tab: 'apps')
  end

  def regenerate_app_token
    app = App.find(params[:app_id])
    if app.regenerate_api_token
      record_activity('updated_app', app)
      flash[:success] = "Novo token gerado para o App \"#{app.name}\"."
    else
      flash[:error] = "Não foi possível regenerar o token de \"#{app.name}\"."
    end
    redirect_to admin_apis_path(tab: 'apps')
  rescue ActiveRecord::RecordNotFound
    flash[:error] = 'App não encontrado.'
    redirect_to admin_apis_path(tab: 'apps')
  end

  def destroy_app
    app = App.find(params[:app_id])
    name = app.name
    if app.destroy
      record_activity('destroyed_app', app)
      flash[:success] = "App \"#{name}\" removido com sucesso."
    else
      flash[:warning] = "Não foi possível remover o App \"#{name}\"."
    end
    redirect_to admin_apis_path(tab: 'apps')
  rescue ActiveRecord::RecordNotFound
    flash[:error] = 'App não encontrado.'
    redirect_to admin_apis_path(tab: 'apps')
  end

  private

  def app_params
    raw = params.require(:app).permit(:name, :code, :active, :all_sites, permissions: [], allowed_site_ids: [])
    raw[:permissions] = App.sanitize_permissions(raw[:permissions])
    raw[:allowed_site_ids] = App.sanitize_site_ids(raw[:allowed_site_ids])
    raw[:permissions] = [] unless params[:app].key?(:permissions)
    raw[:allowed_site_ids] = [] unless params[:app].key?(:allowed_site_ids)
    raw
  end

  def safe_apps_list
    return [] unless App.respond_to?(:table_exists?) && App.table_exists?

    App.order(:name).to_a
  rescue StandardError
    []
  end

  def safe_sites_list
    return [] unless Site.respond_to?(:table_exists?) && Site.table_exists?

    Site.order(:title, :name).select(:id, :title, :name).to_a
  rescue StandardError
    []
  end

  def safe_count(model_class)
    return 0 unless model_class.respond_to?(:table_exists?) && model_class.table_exists?

    model_class.count
  rescue StandardError
    0
  end
end
