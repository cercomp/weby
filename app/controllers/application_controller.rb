# coding: utf-8
class ApplicationController < ActionController::Base
  include ApplicationHelper # In order to user helper methods in controllers
  include SimpleCaptcha::ControllerHelpers

  before_action :redirect_to_ssl, if: :should_be_ssl?

  protect_from_forgery with: :exception, prepend: true
  skip_before_action :verify_authenticity_token, only: [:render_404], raise: false

  before_action :set_tld_length, :set_global_vars
  before_action :set_contrast, :set_locale, :set_view_types
  before_action :maintenance_mode
  before_action :require_user, only: [:admin]
  before_action :configure_permitted_parameters, if: :devise_controller?

  after_action :weby_clear, :count_view

  helper :all
  helper Feedback::MessagesHelper
  helper_method :current_user_session, :sort_direction, :test_permission,
                :current_locale, :current_site, :current_skin, :current_settings, :current_roles_assigned,
                :component_is_available, :markdown_renderer, :weby_builder_mode?


  
  def admin
    return unless is_admin

    @stats = {
      sites_total: Site.count,
      sites_active: Site.where(status: 'active').count,
      sites_inactive: Site.where(status: 'inactive').count,
      users_total: User.count,
      users_admins: User.where(is_admin: true).count,
      users_locked: User.where.not(locked_at: nil).count,
      pages_total: Page.unscoped.count,
      news_total: defined?(Journal::News) ? Journal::News.unscoped.count : 0,
      albums_total: Album.count,
      album_photos_total: AlbumPhoto.count,
      repositories_total: Repository.unscoped.count,
      errors_24h: defined?(ErrorLog) ? ErrorLog.where('created_at >= ?', 24.hours.ago).count : 0,
      errors_total: defined?(ErrorLog) ? ErrorLog.count : 0
    }

    repo_bytes = Repository.unscoped.sum(Arel.sql('COALESCE(archive_file_size, 0)')).to_i
    photo_bytes = AlbumPhoto.sum(Arel.sql('COALESCE(image_file_size, 0)')).to_i
    @total_storage_bytes = repo_bytes + photo_bytes
    @total_storage_mb = (@total_storage_bytes.to_f / (1024 * 1024)).round(2)

    @retention_days = defined?(Weby::MediaGovernanceService) ? Weby::MediaGovernanceService.retention_days : 30
    @trashed_expired_count = Repository.unscoped
                                       .where('deleted_at IS NOT NULL AND deleted_at < ?', Time.current - @retention_days.days)
                                       .count

    # Top 5 sites by total storage (2 fast GROUP BY queries, zero N+1)
    repo_by_site = Repository.unscoped.group(:site_id).sum(Arel.sql('COALESCE(archive_file_size, 0)'))
    photo_by_site = AlbumPhoto.joins(:album).group('albums.site_id').sum(Arel.sql('COALESCE(album_photos.image_file_size, 0)'))
    combined = Hash.new(0)
    repo_by_site.each { |sid, bytes| combined[sid] += bytes.to_i if sid }
    photo_by_site.each { |sid, bytes| combined[sid] += bytes.to_i if sid }
    top_ids = combined.sort_by { |_, b| -b }.first(5).map(&:first)
    sites_map = Site.where(id: top_ids).index_by(&:id)
    @top_storage_sites = top_ids.map do |sid|
      site = sites_map[sid]
      next unless site
      bytes = combined[sid]
      {
        site: site,
        bytes: bytes,
        mb: (bytes.to_f / (1024 * 1024)).round(2)
      }
    end.compact
    @top_storage_max = @top_storage_sites.map { |s| s[:bytes] }.max.to_i

    @recent_sites = Site.order(created_at: :desc).limit(5)
    @recent_errors = defined?(ErrorLog) ? ErrorLog.includes(:site).order(created_at: :desc).limit(5) : []
    @recent_activities = ActivityRecord.includes(:user, :site).order(created_at: :desc).limit(8)

    @system_health = {
      postgres: ActiveRecord::Base.connection.active?,
      redis: check_redis_health,
      vips: defined?(Weby::MediaVariantProcessor) ? Weby::MediaVariantProcessor.vips_available? : false,
      clamav: defined?(Weby::AntivirusScanner) ? Weby::AntivirusScanner.available? : false,
      rails_version: Rails.version,
      ruby_version: RUBY_VERSION
    }

    render 'admin/admin'
  end

  private def check_redis_health
    redis_url = ENV['REDIS_URL'].presence || 'redis://localhost:6379/0'
    Redis.new(url: redis_url, timeout: 1).ping == 'PONG'
  rescue StandardError
    false
  end

  def choose_layout
    if params[:preview_skin].present?
      current_site.skins.find(params[:preview_skin]).theme
    else
      current_site.active_skin.persisted? ? current_site.active_skin.theme : 'weby'
    end
  end

  def weby_builder_mode?
    params[:weby_builder].to_s == '1' &&
      current_user.present? &&
      current_site.present? &&
      test_permission(Sites::Admin::ComponentsController, :index)
  rescue StandardError
    false
  end

  def check_authorization
    unless test_permission(self, action_name)
      respond_to do |format|
        format.json { render json: { errors: [t('access_denied.access_denied')] }, status: :forbidden }
        format.any { render template: 'admin/access_denied', status: :forbidden }
      end
    end
  end

  def test_permission(ctrl, action)
    return false unless current_user
    return true if current_user.is_admin
    return false if current_site && current_site.restrict_theme && ctrl == 'skins'
    return true if current_user.is_local_admin?(current_site)
    ctrl = ctrl.controller_name if ctrl.respond_to? :controller_name
    ctrl = ctrl.split('/')[-1] if ctrl.match(/^\w+\/\w+/)
    @current_rights.fetch(ctrl.to_sym, {}).fetch(action.to_sym, false)
  end

  def set_contrast
    session[:contrast] = params[:contrast] || session[:contrast] || 'no'
    if current_user && current_user.preferences['contrast'].to_i == 1
      view_context.content_for :body_class, 'contrast-mode'
    end
  end

  def set_view_types
    session[:repository_view] = params[:repository_view] || session[:repository_view] || 'thumbs'
    session[:banners_view] = params[:banners_view] || session[:banners_view] || 'list'
  end

  CLICKABLE_MODELS = {
    'banner' => Sticker::Banner
  }.freeze

  def current_site
    case
    when defined?(@current_site)
      return @current_site
    when ApplicationController.is_external_site?(request)
      # search external sites
      @current_site = Weby::Subdomain.find_external_site(request.host)
    when Weby::Subdomain.matches?(request)
      # search subsites
      @current_site = Weby::Subdomain.find_site(Weby::Subdomain.site_id(request))
    end
  end

  def current_skin
    @current_skin ||= current_site.active_skin
  end

  def markdown_renderer
    @markdown_renderer ||= Redcarpet::Markdown.new(Redcarpet::Render::HTML, tables: true)
  end

  # Return Settings as a Hash object
  def current_settings
    Weby::Settings::Weby
  end

  def locale_key
    not_in_site_context? ? :admin : current_site ? current_site.id.to_s : 0
  end

  def set_locale
    session[:locales] ||= {}
    locale = locale_param || session[:locales][locale_key] || I18n.default_locale
    locale = current_user.locale.try(:name) || locale if not_in_site_context? && current_user
    locale = Locale.find_by(id: locale)&.name || I18n.default_locale if locale.to_s.match(/^\d+$/) # fix cases when locale param is ID
    @current_locale = session[:locales][locale_key] = I18n.locale = locale if locale != @current_locale
    session[:locale_atr] = params[:atr] if params[:atr].present?
  end

  def locale_param
    if params[:locale].present?
      avail_locales = current_site.present? ? current_site.locales.map(&:name) : I18n.available_locales
      locale = avail_locales.map{|l| params[:locale].match(/^#{l}/) }.compact.first.to_s
      locale.present? ? locale : nil
    end
  end

  attr_reader :current_locale

  def access_denied
    if current_user
      flash.now[:error] = t('acess_denied')
    else
      flash.now[:error] = t('try_login')
    end
    redirect_back_or_default weby_login_url
  end

  def is_on_mobile?
    devices = 'Android|webOS|iPhone|iPad|iPod|BlackBerry|IEMobile|Opera Mini'
    !!request.user_agent.match(devices)
  end
  helper_method :is_on_mobile?

  def set_tld_length
    if current_site && request.domain
      if Weby::Settings::Weby.domain.present? && !request.host.end_with?(Weby::Settings::Weby.domain)
        tld_len = Weby::Subdomain.cookie_tld_length(current_site.domain)
        request.session_options[:tld_length] = tld_len if tld_len
      end
    end
  end

  def should_be_ssl?(*)
    current_user && Weby::Settings::Weby.login_protocol == 'https' && !request.ssl?
  end

  def redirect_to_ssl
    target = url_for(protocol: 'https://', only_path: false)
    status = request.get? || request.head? ? :moved_permanently : :temporary_redirect
    redirect_to target, status: status
  end

  unless Rails.application.config.consider_all_requests_local
    rescue_from StandardError, with: :render_500
    rescue_from ActionController::RoutingError, with: :render_404
    rescue_from AbstractController::ActionNotFound, with: :render_404
    rescue_from ActionController::UnknownFormat, with: :render_404
    rescue_from ActiveRecord::RecordNotFound, with: :render_404
  end

  rescue_from ActionController::InvalidAuthenticityToken, with: :handle_invalid_authenticity_token
  rescue_from ActionController::InvalidCrossOriginRequest, with: :render_404

  def handle_invalid_authenticity_token(exception = nil)
    logger.warn "Invalid authenticity token on #{request.method} #{request.fullpath} from #{request.remote_ip}: #{exception&.message}"
    msg = t('invalid_authenticity_token', default: 'Sua sessão expirou ou o token de segurança é inválido. Por favor, tente novamente.')
    respond_to do |format|
      format.html do
        flash[:error] = msg
        fallback = current_site ? (is_in_admin_context? ? admin_path : site_path) : root_path
        redirect_back(fallback_location: fallback)
      end
      format.js { render plain: msg, status: :unprocessable_entity }
      format.json { render json: { error: msg }, status: :unprocessable_entity }
      format.all { head :unprocessable_entity }
    end
  end

  # Redirection when the address does not exist
  def render_404(exception = nil)
    @not_found_path = request.path
    @error = exception
    respond_to do |format|
      format.html { render template: 'errors/404', layout: 'weby_pages', status: 404 }
      format.all { head 404 }
    end
  end

  def render_500(exception)
    @error = exception
    @request_id = request.try(:request_id)
    @error_code = ErrorLog.generate_error_code(@request_id)
    filtered_trace = filter_backtrace(exception) || []
    hostname = ErrorLog.safe_hostname

    payload = {
      error_code: @error_code,
      request_id: @request_id,
      timestamp: Time.current.iso8601,
      hostname: hostname,
      site: current_site ? current_site.title : '[no-site]',
      user_id: current_user&.id,
      method: request.try(:request_method),
      url: "#{request.host_with_port}#{request.fullpath}",
      ip: request.remote_ip,
      exception: exception.class.to_s,
      message: exception.message.to_s,
      backtrace: filtered_trace,
      params: (request.filtered_parameters rescue '[unavailable]')
    }

    Rails.logger.error("[WEBY_500] #{payload.to_json}")

    if ENV['RAILS_LOG_TO_STDOUT'].blank?
      begin
        weby_error_logger.error("#{payload.to_json}\n")
      rescue StandardError
      end
    end

    ErrorLog.record_exception(
      error_code: @error_code,
      exception: exception,
      request: request,
      site: current_site,
      user: current_user,
      backtrace: filtered_trace,
      hostname: hostname
    )

    Rollbar.error(exception, error_code: @error_code, request_id: @request_id) if Rails.env.production?

    respond_to do |format|
      format.html { render template: 'errors/500', layout: 'weby_pages', status: 500 }
      format.json { render json: { error: t('server_error_title', default: 'Erro interno do servidor'), error_code: @error_code, request_id: @request_id }, status: 500 }
      format.all { head 500 }
    end
  end

  def weby_error_logger
    @@weby_error_logger ||= begin
      logger = Logger.new("#{Rails.root}/log/error.log", 5, 20.megabytes)
      logger.formatter = ->(_severity, _datetime, _progname, msg) { msg }
      logger
    end
  end

  def count_view
    #TODO This is only counting the global counter on each model, Stats are off for now
    return if is_in_admin_context?
    return if response.status != 200
    return if Weby::Bots.is_a_bot?(request.user_agent)
    # ajax requests are only counted in some cases
    if request.format != 'html'
      return unless @album_photo.present?
    end

    if current_site
      photo_only_xhr = (controller_name == 'album_photos' && request.xhr?)
      if Weby.redis
        begin
          Weby.redis.pipelined do |pipeline|
            unless photo_only_xhr
              pipeline.hincrby('weby:views:sites', current_site.id.to_s, 1)
              pipeline.hincrby('weby:views:pages', @page.id.to_s, 1) if @page
              pipeline.hincrby('weby:views:albums', @album.id.to_s, 1) if @album
              pipeline.hincrby('weby:views:news', @news.id.to_s, 1) if @news && @news.is_a?(Journal::News)
              pipeline.hincrby('weby:views:events', @event.id.to_s, 1) if @event
            end
            pipeline.hincrby('weby:views:album_photos', @album_photo.id.to_s, 1) if @album_photo
          end
          Weby::ViewsSyncService.schedule_periodic_sync!
        rescue StandardError => e
          Rails.logger.warn("Redis view count buffer error: #{e.message}. Falling back to DB.")
          increment_views_in_db(photo_only: photo_only_xhr)
        end
      else
        increment_views_in_db(photo_only: photo_only_xhr)
      end
    end
  end

  def increment_views_in_db(photo_only: false)
    unless photo_only
      Page.increment_counter :view_count, @page.id if @page
      Album.increment_counter :view_count, @album.id if @album
      Site.increment_counter :view_count, current_site.id
      Journal::News.increment_counter :view_count, @news.id if @news && @news.is_a?(Journal::News)
      Calendar::Event.increment_counter :view_count, @event.id if @event
    end
    AlbumPhoto.increment_counter :view_count, @album_photo.id if @album_photo
  end

  # NOTE Review this method to include the extensions
  def count_click
    model_key = params[:model].to_s
    model_class = CLICKABLE_MODELS[model_key]
    raw_id = params[:id].to_s

    unless model_class && raw_id.match?(/\A\d+\z/)
      Rails.logger.warn("[Weby::Security] Rejected count_click request model=#{model_key.truncate(40).inspect} id=#{raw_id.truncate(40).inspect}")
      return head :bad_request
    end

    model_class.increment_counter(:click_count, raw_id)
    head :ok
  end

  # Verify external site
  def self.is_external_site?(request)
    return false if ['localhost', '127.0.0.1'].include?(request.host) || request.host.end_with?('.localhost')
    return Weby::Settings::Weby.domain.present? && !request.host.include?(Weby::Settings::Weby.domain)
  end

  def self.get_domain_external_site(request)
    return request.host
  end

  protected

  def resource_class
    parts = controller_path.split('/')
    parts.delete_if { |part| part.match(/admin|sites/) && part != parts[-1] }.join('/')
  end

  # carrega o recurso de um controller
  # ex: /users/2
  #
  # busca por um elemento @user (get_resource_ivar), caso ele já tenha sido carregado
  # caso seja null, ele seta essa variavel sempre com o padrão Model.find(params[:id])
  # para mudar o comportamento basta sobreescrever esse methodo, por exemplo:
  #
  # def resource
  #   get_resource_ivar || set_resource_ivar(self.controller_name.classify.constantize.send(:find_by_token, params[:token]))
  # end
  #
  # kudos para @josevalim em https://github.com/josevalim/inherited_resources
  def resource
    #get_resource_ivar || set_resource_ivar(controller_name.classify.constantize.send(:find, params[:id]))
    model_class = resource_class
    get_resource_ivar || set_resource_ivar(model_class.classify.constantize.send(:find, params[:id]))
  end

  # strong parameter to load in devise
  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up) { |u|
      u.permit(:login, :email, :first_name, :last_name, :password,
               :password_confirmation)
    }
  end

  private

  # Search for a variable with the same name of the controller
  # eg. if it is the Users controller it will search for
  # @user
  def get_resource_ivar
    instance_variable_get("@#{controller_name.singularize}")
  end

  # Defines one variable with the same name of the controlller
  # eg. if it is the Users controller it will create
  # @user with the given param
  def set_resource_ivar(resource)
    instance_variable_set("@#{controller_name.singularize}", resource)
  end

  def filter_backtrace(exception)
    if backtrace = exception.backtrace
      if defined?(Rails.root)
        backtrace.map { |line| line.include?(Rails.root.to_s) ? line.sub(Rails.root.to_s, '') : nil }.compact
      else
        backtrace
      end
    end
  end

  def is_admin
    return true if current_user.is_admin
    flash[:error] = t('only_admin')

    redirect_back(fallback_location: admin_path)
  end

  def global_or_local_admin
    return true if current_user.is_local_admin?(current_site.id) || current_user.is_admin
    flash[:error] = t('only_admin')

    redirect_back(fallback_location: admin_path)
  end

  def global_or_subsite_admin
    return true if current_user.is_local_admin?(params[:id]) || current_user.is_admin
    flash[:error] = t('only_admin')

    redirect_back(fallback_location: admin_path)
  end

  def current_user_session
    user_session
  end

  def current_roles_assigned
    return [] unless current_user
    if @site
      # Get all the user's roles related to a site
      @current_roles_assigned ||= current_user.roles.where(['site_id IS NULL OR site_id = ?', @site.id])
    else
      # Get the global roles
      @current_roles_assigned ||= current_user.roles.where(site_id: nil)
    end
  end

  def require_user
    authenticate_user!
  end

  def require_no_user
    if current_user
      store_location
      # flash[:error] = t("no_need_to_login")
      redirect_to admin_path
      return false
    end
  end

  def store_location
    session[:return_to] = request.fullpath || request.referer
  end

  def redirect_back_or_default(default)
    session[:return_to] ? redirect_to(session[:return_to]) : redirect_to(default)
    session[:return_to] = nil
  end

  # Defines global variables
  def set_global_vars
    @site = current_site

    Weby::Cache.request[:domain] = request.domain || request.remote_ip
    Weby::Cache.request[:subdomain] = request.subdomain
    Weby::Cache.request[:port] = request.port
    Weby::Cache.request[:current_user] = current_user

    params[:per_page] ||= per_page_default

    @current_rights = {}
    current_roles_assigned.each do |role|
      if role.permissions != "Admin"
        role.permissions_hash.each do |controller, rights|
          if current_site && current_site.restrict_theme && controller == 'skins'
            next
          end
          rights.each do |right|
            Weby::Rights.actions(controller, right).each do |action|
              (@current_rights[controller.to_sym] ||= {})[action.to_sym] = true
            end
          end
        end
      end
    end

    if is_in_admin_context?
      # An global variable exclusive for the backend
    else
      if @site

        load_global_menus = proc do
          menus = {}
          @site.menus.includes(menu_items: :target).each do |menu|
            menus[menu.id] = menu
          end
          menus
        end

        @global_menus = if Rails.env.development?
          load_global_menus.call
        else
          Rails.cache.fetch("site:#{@site.id}:global_menus:#{@site.updated_at.to_i}", expires_in: 30.minutes, &load_global_menus)
        end

        @global_components = {}
        @current_skin = params[:preview_skin].present? ? current_site.skins.find(params[:preview_skin]) : current_site.active_skin
        if @current_skin.persisted?
          components = @current_skin.components.where(publish: true).order('position asc')
          comp_select = lambda { |place_holder|
            components.select { |comp| comp.place_holder == place_holder }.map do |component|
              comp = { component: component }
              if component.is_group?
                comp[:children] = comp_select.call(component.id.to_s)
              end
              comp
            end
          }
          @current_skin.base_theme.layout['placeholders'].map { |place| place['names'] }.flatten.each do |place_holder|
            @global_components[place_holder.to_sym] = comp_select.call(place_holder)
          end
        end

        @main_width = nil
        if @site.try(:body_width)
          @main_width = @site.body_width.to_i
        end
      end
    end
  end

  def component_is_available(comp_name)
    if (comp = Weby::Components.components[comp_name.to_sym])
      if comp[:group] != :weby
        return false unless current_site.extensions.select { |extension| extension.name == comp[:group].to_s }.any?
      end
    end
    Weby::Components.is_enabled? comp_name
  end

  def components_template_is_available(skin, comp_name)
    name = comp_name.split('|').second
    skin.base_theme&.components_templates&.key?(name)
  end

  def weby_clear
    Weby::Cache.request.clear
    Weby::Settings.clear
  end

  # Used to sort tables by any column
  def sort_direction
    %w(asc desc).include?(params[:direction]) ? params[:direction] : 'asc'
  end

  def desc_default_direction
    params[:direction] = 'desc' if params[:direction].blank?
  end

  # NOTE overwrite devise url helpers
  def new_session_path(_arg)
    login_path
  end

  def after_sign_in_path_for(_args)
    session[:return_to] || root_path
  end

  def record_activity(note, loggeable, differences: nil)
    # real_ip = request.env['HTTP_X_FORWARDED_FOR'] || request.remote_ip
    # if !ActivityRecord.where(user_id: current_user.id, site_id: current_site.id, controller: controller_name, action: action_name, loggeable: loggeable,
    @activity = ActivityRecord.new
    @activity.user_id = current_user.try(:id)
    @activity.site_id = current_site.try(:id) if current_site
    @activity.note = note
    @activity.browser = request.user_agent
    @activity.ip_address = request.remote_ip
    @activity.controller = controller_name
    @activity.action = action_name
    @activity.params = params.inspect
    @activity.loggeable = loggeable

    diffs = differences || ActivityRecord.extract_changes(loggeable)
    @activity.differences = diffs if @activity.has_attribute?(:differences) && diffs.present?

    @activity.save!
    @activity
    # end
  end

  def maintenance_mode
    if Weby::Settings::Weby.maintenance_mode == 'true' && !current_user.try(:is_admin?) && is_in_admin_context?
      render template: 'errors/maintenance', layout: 'weby_pages'
    end
  end

  #FINDERS

  def find_page
    if params[:id].match(/^\d+\-?/)
      @page = current_site.pages.find(params[:id])
    else
      @page = current_site.pages.find_by(slug: params[:id])
    end
  end

  def find_album
    _id = params[:album_id] || params[:id]
    if _id.match(Album::SLUG_PATTERN)
      @album = current_site.albums.find_by(slug: _id)
    else
      @album = current_site.albums.find(_id)
    end
  end

end
