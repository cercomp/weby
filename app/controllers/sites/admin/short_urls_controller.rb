class Sites::Admin::ShortUrlsController < ApplicationController
  before_action :require_user
  before_action :check_authorization
  before_action :ensure_shortener_extension
  before_action :find_short_url, only: [:edit, :update, :destroy, :toggle]

  helper_method :sort_column

  respond_to :html, :js, :json

  def index
    params[:direction] ||= 'desc'

    @short_urls = current_site.short_urls
      .includes(:user)
      .with_search(params[:search])
      .order(
        Weby::SortSanitizer.sanitize(
          sort_column,
          sort_direction,
          allowed: ShortUrl::ALLOWED_SORT_COLUMNS,
          default_column: 'short_urls.created_at',
          default_direction: 'desc'
        )
      )
      .page(params[:page]).per(params[:per_page])
  end

  def new
    @short_url = current_site.short_urls.new(
      active: true,
      target_url: params[:target_url].to_s.strip,
      title: params[:title].to_s.strip
    )
  end

  def create
    @short_url = current_site.short_urls.new(short_url_params)
    @short_url.user = current_user
    @short_url.request_host = request.host
    @short_url.target_url = ShortUrl.normalize_target_url_value(@short_url.target_url, request_host: request.host)

    if @short_url.save
      record_activity('created_short_url', @short_url)
      flash[:success] = t('.created', default: 'URL curta criada com sucesso.')
      redirect_to site_admin_short_urls_path
    else
      render :new
    end
  end

  def edit
  end

  def update
    @short_url.assign_attributes(short_url_params)
    @short_url.request_host = request.host
    @short_url.target_url = ShortUrl.normalize_target_url_value(@short_url.target_url, request_host: request.host)

    if @short_url.save
      record_activity('updated_short_url', @short_url)
      flash[:success] = t('.updated', default: 'URL curta atualizada com sucesso.')
      redirect_to site_admin_short_urls_path
    else
      render :edit
    end
  end

  def toggle
    @short_url.update(active: !@short_url.active?)
    record_activity('updated_short_url', @short_url)
    flash[:success] = t('successfully_updated')
    redirect_back(fallback_location: site_admin_short_urls_path)
  end

  def destroy
    if @short_url.destroy
      record_activity('destroyed_short_url', @short_url)
      flash[:success] = t('successfully_deleted')
    else
      flash[:error] = t('could_not_delete')
    end
    redirect_to site_admin_short_urls_path
  end

  def destroy_many
    ids = params[:ids].to_s.split(',').map(&:strip).reject(&:blank?)
    current_site.short_urls.where(id: ids).find_each do |short_url|
      short_url.destroy
      record_activity('destroyed_short_url', short_url)
    end
    flash[:success] = t('successfully_deleted_many')
    redirect_back(fallback_location: site_admin_short_urls_path)
  end

  def quick_create
    short_url = ShortUrl.find_or_create_for_site!(
      site: current_site,
      target_url: params[:target_url],
      title: params[:title],
      user: current_user,
      request_host: request.host
    )

    render json: {
      id: short_url.id,
      code: short_url.code,
      short_path: short_url.short_path,
      short_url: short_url.full_short_url(request.base_url),
      target_url: short_url.target_url
    }, status: :ok
  rescue ActiveRecord::RecordInvalid => e
    render json: { error: e.record.errors.full_messages.to_sentence }, status: :unprocessable_entity
  end

  private

  def ensure_shortener_extension
    return if current_site&.has_extension('shortener')

    flash[:error] = t('extensions.shortener.disabled', default: 'A extensão Encurtador de URLs não está ativada neste site.')
    redirect_to site_admin_extensions_path
  end

  def find_short_url
    @short_url = current_site.short_urls.find(params[:id])
  end

  def sort_column
    params[:sort] || 'short_urls.created_at'
  end

  def short_url_params
    params.require(:short_url).permit(:code, :target_url, :title, :active, :expires_at)
  end
end
