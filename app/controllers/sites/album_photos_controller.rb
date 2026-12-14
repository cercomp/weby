class Sites::AlbumPhotosController < ApplicationController
  layout :choose_layout

  before_action :reject_non_js_show, only: [:show]
  before_action :reject_bot_download, only: [:download]
  before_action :find_album, only: [:show, :download, :register_view]
  before_action :find_visible_album_photo, only: [:show, :download, :register_view]
  skip_after_action :count_view, only: [:register_view]

  respond_to :js, :json

  def show
    all_photos = @album.album_photos.order(:position, :id).to_a
    @total_photos = all_photos.size
    @current_photo_index = (all_photos.index(@album_photo) || 0) + 1
    @pending_photo_views = Weby::ViewsSyncService.pending_counts('weby:views:album_photos', all_photos.map(&:id))
    @current_photo_views = @album_photo.view_count.to_i + @pending_photo_views[@album_photo.id].to_i
    album_categories = @album.category_list.to_a

    # Prepara manifesto com todas as fotos do álbum para navegação contínua na galeria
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
        categories: album_categories
      }
    end
  end

  def register_view
    if request.user_agent.blank? || Weby::Bots.is_a_bot?(request.user_agent)
      return head :forbidden
    end

    total_views = Weby::ViewsSyncService.increment_photo_view!(@album_photo)
    render json: { views: total_views }
  end

  def download
    image = @album_photo.image
    filename = image.original_filename || "foto_#{@album_photo.id}.jpg"

    if image.options[:storage] == :s3
      disposition = ActionDispatch::Http::ContentDisposition.format(
        disposition: 'attachment',
        filename: filename
      )
      presigned_url = image.s3_object(:o).presigned_url(
        :get,
        expires_in: Weby::AlbumZipService::PRESIGNED_URL_TTL,
        response_content_disposition: disposition
      )
      redirect_to(presigned_url, allow_other_host: true)
    else
      # Para arquivos locais, envia o arquivo diretamente
      file_path = image.path(:o)
      if File.exist?(file_path)
        send_file file_path, filename: filename, disposition: 'attachment', type: image.content_type
      else
        # Se o arquivo não for encontrado, retorna um erro 404
        raise ActiveRecord::RecordNotFound
      end
    end
  end

  private

  def reject_bot_download
    head :forbidden if bot_or_crawler_request?
  end

  def bot_or_crawler_request?
    ua = request.user_agent.to_s
    return true if ua.blank? || Weby::Bots.is_a_bot?(ua)

    ua.match?(/spider|scrapy|curl|wget|python-requests|go-http-client|bytespider|petalbot|semrush|ahrefs|mj12bot|dotbot|yandex/i)
  end

  def reject_non_js_show
    if request.xhr? && (request.format.js? || request.format == Mime::ALL)
      request.format = :js
      return
    end

    if request.format.html?
      render_404
    else
      head :not_found
    end
  end

  def find_album
    raise ActiveRecord::RecordNotFound unless current_site

    _id = params[:album_id] || params[:id]
    raise ActiveRecord::RecordNotFound unless _id.present?

    @album = current_site.albums.find_by(slug: _id)
    @album ||= current_site.albums.find_by(id: _id) if _id.to_s.match?(/\A\d+\z/)
    raise ActiveRecord::RecordNotFound unless @album
  end

  def find_visible_album_photo
    raise ActiveRecord::RecordNotFound if !@album.publish && @album.user != current_user && !current_user&.is_admin?

    photo_id = params[:id].to_s
    @album_photo = photo_id.match?(/\A\d+\z/) ? @album.album_photos.find_by(id: photo_id) : nil
    @album_photo ||= @album.album_photos.find_by(slug: photo_id)
    raise ActiveRecord::RecordNotFound unless @album_photo
  end
end
