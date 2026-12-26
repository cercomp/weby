class Sites::Admin::BackupsController < ApplicationController
  before_action :require_user
  before_action :check_authorization

  respond_to :html, :json

  def index
    respond_to do |format|
      format.html
    end
  end

  def generate
    backup_options = params.permit(
      :pages, :news, :events, :repositories, :files,
      :banners, :menus, :themes, :extensions, :locales, :messages
    ).to_h

    service = Weby::SiteBackupService.new(
      current_site,
      format_type: params[:type],
      options: backup_options
    )

    if service.s3_configured?
      if service.cached_ready?
        redirect_to(service.presigned_download_url, allow_other_host: true)
      else
        state = service.enqueue_if_needed!
        respond_to do |format|
          format.json { render json: state, status: :accepted }
          format.html do
            flash[:info] = t('backup_processing', default: 'Backup em geração em segundo plano. Tente baixar novamente em alguns instantes.')
            redirect_back(fallback_location: site_admin_backups_path)
          end
        end
      end
      return
    end

    unless service.cached_ready?
      service.build_zip!
    end
    send_file(service.local_cache_path, type: 'application/zip', filename: service.zip_filename)
  end

  def import
    uploaded_io = params[:upload]
    import_context = Weby::ImportContext.new
    case uploaded_io.original_filename
    when /\.xml/
      parser = Nori.new
      attrs = parser.parse(uploaded_io.read)
    when /\.json/
      attrs = JSON.parse uploaded_io.read
    end

    attrs = attrs['site'] if attrs && attrs['site']

    if attrs
      ActiveRecord::Base.transaction do
        current_site.repositories.import(attrs['repositories'], user: current_user.id, site_id: current_site.id, import_context: import_context) if attrs['repositories']
        current_site.own_banners.import(attrs['own_banners'], user: current_user.id, site_id: current_site.id, import_context: import_context) if attrs['own_banners']
        current_site.pages.import(attrs['pages'], user: current_user.id, site_id: current_site.id, import_context: import_context) if attrs['pages']
        current_site.own_news.import(attrs['own_news'], user: current_user.id, site_id: current_site.id, import_context: import_context) if attrs['own_news']
        current_site.events.import(attrs['events'], user: current_user.id, site_id: current_site.id, import_context: import_context) if attrs['events']
        current_site.menus.import(attrs['menus'], import_context: import_context) if attrs['menus']
        current_site.skins.import(attrs['skins'], site_id: current_site.id, import_context: import_context) if attrs['skins']
        current_site.extensions.import(attrs['extensions'], site_id: current_site.id) if attrs['extensions']
        current_site.messages.import(attrs['messages']) if attrs['messages']
      end
    end

    flash[:success] = "Processo concluído"
    redirect_back(fallback_location: site_admin_backups_path)
  rescue Weby::SafeHashSerializer::UnsafePayloadError => e
    Rails.logger.warn("[Weby::Security] Rejected unsafe backup payload for site_id=#{current_site&.id}: #{e.message}")
    flash[:error] = t('invalid_backup_payload', default: 'Arquivo de backup contém configuração inválida ou não permitida.')
    redirect_back(fallback_location: site_admin_backups_path)
  end

  private

  def read_files_for_zip site
    if Weby::StorageClient.configured?(:default)
      bucket = Weby::StorageClient.build_s3_bucket(:default)
      prefix = "up/#{site.id}/"
      bucket.objects(prefix: prefix).map do |obj|
        file = bucket.object(obj.key)
        [file, obj.key.gsub(prefix, 'repository/')]
      end
    else
      repository = "public/up/#{site.id}"
      Find.find(repository).map do |path|
        Find.prune if File.basename(path)[0] == '.'
        dest = /#{repository}\/(\w.*)/.match(path)
        [path, dest ? "repository/#{dest[1]}" : nil]
      end
    end
  end

end
