class Sites::AlbumsController < ApplicationController
  include CheckSlug

  layout :choose_layout

  helper_method :sort_column
  before_action :check_current_site, :load_extension
  before_action :find_album, :ensure_album_visible!, only: [:show, :generate, :prepare_download, :download_status]

  respond_to :html, :js, :json

  def index
    # desc_default_direction
    @albums = get_albums
    respond_with(@albums) do |format|
      format.json { render json: @albums, root: 'albums', meta: { total: @albums.total_count } }
    end
  end

  def show
    # Lógica para garantir múltiplos de 3 por página, exceto na última
    all_photos = @album.album_photos.order(:position)
    total_photos = all_photos.count
    page = params[:page].to_i > 0 ? params[:page].to_i : 1
    
    # Calcula quantas fotos por página (múltiplo de 3)
    photos_per_page = 30
    
    # Calcula o offset baseado na página
    offset = (page - 1) * photos_per_page
    
    # Pega as fotos da página atual
    photos = all_photos.offset(offset).limit(photos_per_page)
    
    # Se não for a última página, garante múltiplo de 3
    if (offset + photos.size) < total_photos
      remainder = photos.size % 3
      if remainder > 0
        photos = photos.first(photos.size - remainder)
      end
    end
    
    # Cria objeto de paginação compatível via Pagy
    @photos = Weby::Pagination.paginate_array(photos.to_a, total_count: total_photos).page(page).per(photos_per_page)

    @pending_photo_views = Weby::ViewsSyncService.pending_counts('weby:views:album_photos', all_photos.pluck(:id))
    @album_view_count = @album.view_count.to_i + Weby::ViewsSyncService.pending_counts('weby:views:albums', [@album.id])[@album.id].to_i

    # Prepara manifesto com todas as fotos do álbum para navegação contínua na galeria (sem parar no fim da página)
    @all_photos_json = all_photos.map do |p|
      {
        id: p.id,
        fullUrl: p.image.url(:o),
        previewUrl: p.image.url(:f),
        thumbUrl: p.image.url(:t),
        title: @album.title,
        description: p.description.to_s,
        downloadUrl: download_site_album_album_photo_path(@album.slug, p),
        viewUrl: register_view_site_album_album_photo_path(@album.slug, p),
        views: p.view_count.to_i + @pending_photo_views[p.id].to_i,
        categories: @album.category_list.to_a
      }
    end

    respond_with(@photos) do |format|
      format.html
      format.js
      format.json do
        render json: {
          album_title: @album.title,
          total_photos: total_photos,
          photos: @all_photos_json
        }
      end
    end
  end

  def generate
    return head :forbidden if bot_or_crawler_request?

    service = album_zip_service
    if service.cached_ready?
      if service.s3_configured?
        return redirect_to(service.presigned_download_url, allow_other_host: true)
      end

      return send_file(
        service.local_cache_path,
        filename: service.zip_filename,
        type: 'application/zip',
        disposition: 'attachment'
      )
    end

    if service.s3_configured?
      unless request.post?
        if request.xhr? || request.format.json?
          response.set_header('Allow', 'POST')
          return render json: { error: 'method_not_allowed' }, status: :method_not_allowed
        end

        return redirect_to(site_album_path(@album.slug))
      end

      return head :unprocessable_entity if @album.album_photos.none?

      result = service.enqueue_if_needed!
      response.set_header('Retry-After', '5')
      if request.xhr? || request.format.json?
        return render json: download_status_payload(result[:status]), status: :accepted
      end

      return redirect_to(
        site_album_path(@album.slug),
        notice: t('sites.albums.download_preparing', default: 'O download do álbum está sendo preparado em segundo plano. Aguarde alguns instantes e clique novamente em baixar.')
      )
    end

    stream_generated_zip(service)
  end

  def prepare_download
    return head :forbidden if bot_or_crawler_request?
    return render json: { status: 'empty', error: 'album_empty' }, status: :unprocessable_entity if @album.album_photos.none?

    result = album_zip_service.enqueue_if_needed!
    render json: download_status_payload(result[:status])
  end

  def download_status
    return head :forbidden if bot_or_crawler_request?

    result = album_zip_service.status
    render json: download_status_payload(result[:status], error: result[:error])
  end

  private

  ALLOWED_SORT_COLUMNS = %w[
    albums.id
    albums.created_at
    albums.updated_at
    albums.view_count
    albums.photos_count
    albums.publish
  ].freeze

  def sort_column
    Weby::SortSanitizer.sanitize_column(params[:sort], allowed: ALLOWED_SORT_COLUMNS, default: 'albums.id')
  end

  def get_albums
    params[:direction] ||= 'desc'

    find_album_tag
    (@album_tag || current_site).albums.published.
      with_search(params[:search], params.fetch(:search_type, 1).to_i).
      order(Weby::SortSanitizer.sanitize(sort_column, sort_direction, allowed: ALLOWED_SORT_COLUMNS, default_column: 'albums.id', default_direction: 'desc')).
      page(params[:page]).per(params[:per_page])
  end

  def find_album_tag
    if params[:album_tag].present?
      @album_tag = if params[:album_tag].match(/^\d+$/)
        current_site.album_tags.find(params[:album_tag])
      else
        current_site.album_tags.find_by(slug: params[:album_tag])
      end
    end
  end

  def album_zip_service
    @album_zip_service ||= Weby::AlbumZipService.new(@album)
  end

  def download_status_payload(status, error: nil)
    payload = { status: status }
    if status == 'ready'
      payload[:download_url] = album_zip_service.s3_configured? ? album_zip_service.presigned_download_url : generate_site_album_path(@album.slug)
    elsif error.present?
      payload[:error] = error
    end
    payload
  end

  def stream_generated_zip(service)
    require 'zip/zip'
    require 'tmpdir'

    dir = Dir.mktmpdir("album_#{@album.id}_")
    zipname = service.zip_filename
    zip_dir = File.join(dir, zipname)
    streaming_assigned = false

    begin
      Zip::ZipFile.open(zip_dir, Zip::ZipFile::CREATE) do |zipfile|
        service.write_entries_to_zip(zipfile, read_files_for_zip(current_site))
      end

      headers['Content-Type'] = 'application/zip'
      headers['Content-Disposition'] = ActionDispatch::Http::ContentDisposition.format(disposition: 'attachment', filename: zipname)
      headers['Content-Length'] = File.size(zip_dir).to_s if File.exist?(zip_dir)
      self.response_body = Enumerator.new do |yielder|
        File.open(zip_dir, 'rb') do |f|
          while (chunk = f.read(64.kilobytes))
            yielder << chunk
          end
        end
      ensure
        FileUtils.rm_rf(dir)
      end
      streaming_assigned = true
    ensure
      FileUtils.rm_rf(dir) unless streaming_assigned
    end
  end

  def read_files_for_zip(_site = current_site)
    album_zip_service.source_entries
  end

  def load_extension
    @extension = current_site.extensions.find_by(name: 'gallery')
  end

  def check_current_site
    render_404 unless current_site
  end

  def ensure_album_visible!
    raise ActiveRecord::RecordNotFound if @album.nil? || (!@album.publish && @album.user != current_user)
  end

  def bot_or_crawler_request?
    ua = request.user_agent.to_s
    return true if ua.blank? || Weby::Bots.is_a_bot?(ua)

    ua.match?(/spider|scrapy|curl|wget|python-requests|go-http-client|bytespider|petalbot|semrush|ahrefs|mj12bot|dotbot|yandex/i)
  end
end
