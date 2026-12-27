class Sites::Admin::UploadsController < ApplicationController
  before_action :require_user
  before_action :check_upload_authorization

  def presign
    upload_scope = params[:scope].to_s == 'album' ? :album : :repository
    max_bytes = max_bytes_for_scope(upload_scope)

    result = Weby::DirectUploadService.presign(
      site_id: current_site.id,
      filename: params[:filename],
      content_type: params[:content_type],
      byte_size: params[:byte_size],
      upload_scope: upload_scope,
      max_bytes: max_bytes
    )

    render json: result, status: :ok
  rescue Weby::DirectUploadService::ValidationError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def complete
    upload_scope = params[:scope].to_s == 'album' ? :album : :repository
    max_bytes = max_bytes_for_scope(upload_scope)

    verified = Weby::DirectUploadService.verify_uploaded_object(
      site_id: current_site.id,
      key: params[:key],
      upload_scope: upload_scope,
      max_bytes: max_bytes
    )

    render json: { status: 'verified', upload: verified }, status: :ok
  rescue Weby::DirectUploadService::ValidationError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def multipart_init
    upload_scope = params[:scope].to_s == 'album' ? :album : :repository
    result = Weby::DirectUploadService.create_multipart(
      site_id: current_site.id,
      filename: params[:filename],
      content_type: params[:content_type],
      byte_size: params[:byte_size],
      upload_scope: upload_scope,
      max_bytes: max_bytes_for_scope(upload_scope)
    )
    render json: result, status: :ok
  rescue Weby::DirectUploadService::ValidationError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def multipart_complete
    upload_scope = params[:scope].to_s == 'album' ? :album : :repository
    verified = Weby::DirectUploadService.complete_multipart(
      site_id: current_site.id,
      key: params[:key],
      upload_id: params[:upload_id],
      parts: params[:parts].to_a.map { |p| p.respond_to?(:to_unsafe_h) ? p.to_unsafe_h : p },
      upload_scope: upload_scope
    )
    render json: { status: 'verified', upload: verified }, status: :ok
  rescue Weby::DirectUploadService::ValidationError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def check_upload_authorization
    controller_class = params[:scope].to_s == 'album' ? Sites::Admin::AlbumPhotosController : Sites::Admin::RepositoriesController
    return if check_permission(controller_class, [:new, :create])

    head :forbidden
  end

  def max_bytes_for_scope(upload_scope)
    if upload_scope == :album && current_site
      ext = current_site.extensions.find_by(name: 'gallery')
      return 1.megabyte if ext&.limit_photo_size.to_i == 1
    end

    Weby::StorageClient.max_file_size_bytes
  end
end
