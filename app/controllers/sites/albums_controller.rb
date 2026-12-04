class Sites::AlbumsController < ApplicationController
  include CheckSlug

  layout :choose_layout

  helper_method :sort_column
  before_action :check_current_site, :load_extension
  before_action :find_album, :ensure_album_visible!, only: [:show, :generate]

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
    
    # Cria objeto de paginação compatível com Kaminari
    @photos = Kaminari.paginate_array(photos.to_a, total_count: total_photos).page(page).per(photos_per_page)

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
        views: p.view_count.to_i,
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
    if bot_or_crawler_request?
      return head :forbidden
    end

    require 'zip/zip'
    require 'find'
    require 'fileutils'
    require 'tmpdir'

    dir = Dir.mktmpdir("album_#{@album.id}_")
    zipname = "album_#{@album.title.parameterize}_#{Time.now.strftime('%d-%m-%Y')}.zip"
    zip_dir = File.join(dir, zipname)
    streaming_assigned = false

    begin
      Zip::ZipFile.open(zip_dir, Zip::ZipFile::CREATE) do |zipfile|
        read_files_for_zip(current_site).each do |file, entry_path|
          begin
            if file.is_a?(String)
              zipfile.add(entry_path, file) if entry_path
            elsif file.is_a?(Aws::S3::Object)
              zipfile.get_output_stream(entry_path) do |f|
                f.write(file.get.body.read)
              end
            end
          rescue Zip::ZipEntryExistsError
          end
        end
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

  private

  def sort_column
    params[:sort] || 'albums.id'
  end

  def get_albums
    params[:direction] ||= 'desc'

    find_album_tag
    (@album_tag || current_site).albums.published.
      with_search(params[:search], params.fetch(:search_type, 1).to_i).
      order(sort_column + ' ' + sort_direction).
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

  def read_files_for_zip site
    if ENV['STORAGE_HOST_ALBUM'].present?
      s3 = Aws::S3::Resource.new(
        credentials: Aws::Credentials.new(ENV['STORAGE_ACCESS_KEY_ALBUM'], ENV['STORAGE_ACCESS_SECRET_ALBUM']),
        region: 'us-east-1',
        endpoint: "https://#{ENV['STORAGE_HOST_ALBUM']}",
        force_path_style: true
      )
      bucket = s3.bucket(ENV['STORAGE_BUCKET_ALBUM'])
      prefix = "up/#{site.id}/albums/#{@album.id}/o"
      bucket.objects(prefix: prefix).map do |obj|
        file = bucket.object(obj.key)
        [file, obj.key.gsub(prefix, 'album/')]
      end
    elsif ENV['STORAGE_HOST'].present?
      s3 = Aws::S3::Resource.new(
        credentials: Aws::Credentials.new(ENV['STORAGE_ACCESS_KEY'], ENV['STORAGE_ACCESS_SECRET']),
        region: 'us-east-1',
        endpoint: "https://#{ENV['STORAGE_HOST']}",
        force_path_style: true
      )
      bucket = s3.bucket(ENV['STORAGE_BUCKET'])
      prefix = "up/#{site.id}/albums/#{@album.id}/o"
      bucket.objects(prefix: prefix).map do |obj|
        file = bucket.object(obj.key)
        [file, obj.key.gsub(prefix, 'album/')]
      end
    else
      repository = "public/up/#{site.id}/albums/#{@album.id}/o"
      Find.find(repository).map do |path|
        Find.prune if File.basename(path)[0] == '.'
        dest = /#{repository}\/(\w.*)/.match(path)
        [path, dest ? "album/#{dest[1]}" : nil]
      end
    end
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
