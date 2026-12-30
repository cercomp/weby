# frozen_string_literal: true

class Sites::Admin::ApisController < ApplicationController
  before_action :require_user
  before_action :is_admin

  def index
    @is_site_scope = true
    @apis_index_path = site_admin_apis_path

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
        @apps = []
        @apps_count = 0
        @new_app = nil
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

  private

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

  def safe_site_short_urls_count
    return 0 unless current_site && current_site.respond_to?(:short_urls)

    current_site.short_urls.count
  rescue StandardError
    0
  end
end
