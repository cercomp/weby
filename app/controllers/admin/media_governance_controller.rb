class Admin::MediaGovernanceController < ApplicationController
  before_action :require_user
  before_action :is_admin

  ALLOWED_SORT_COLUMNS = %w[site repositories_count album_photos_count total_bytes].freeze

  helper_method :sort_column, :sort_direction

  def index
    @retention_days = Weby::MediaGovernanceService.retention_days
    @vips_available = Weby::MediaVariantProcessor.vips_available?
    @clamav_available = Weby::AntivirusScanner.available?
    @trashed_expired_count = Repository.unscoped
                                       .where('deleted_at IS NOT NULL AND deleted_at < ?', Time.current - @retention_days.days)
                                       .count

    @sort = sort_column
    @direction = sort_direction
    @per_page = [[(params[:per_page].presence || per_page_default).to_i, 1].max, 100].min

    # Aggregated per-site metrics via 2 fast GROUP BY queries (avoids N+1)
    repo_stats = Repository.unscoped
                           .group(:site_id)
                           .pluck(:site_id, Arel.sql('COUNT(*)'), Arel.sql('COALESCE(SUM(archive_file_size), 0)'))
                           .each_with_object({}) { |(sid, cnt, bytes), h| h[sid] = [cnt.to_i, bytes.to_i] }

    photo_stats = AlbumPhoto.joins(:album)
                            .group('albums.site_id')
                            .pluck('albums.site_id', Arel.sql('COUNT(*)'), Arel.sql('COALESCE(SUM(album_photos.image_file_size), 0)'))
                            .each_with_object({}) { |(sid, cnt, bytes), h| h[sid] = [cnt.to_i, bytes.to_i] }

    sites_scope = Site.all
    if params[:search].present?
      term = "%#{params[:search].to_s.strip.downcase}%"
      sites_scope = sites_scope.where('LOWER(sites.name) LIKE :q OR LOWER(COALESCE(sites.title, \'\')) LIKE :q', q: term)
    end

    all_usages = sites_scope.pluck(:id, :name, :title).map do |site_id, site_name, site_title|
      r_count, r_bytes = repo_stats[site_id] || [0, 0]
      p_count, p_bytes = photo_stats[site_id] || [0, 0]
      total_bytes = r_bytes + p_bytes
      {
        site_id: site_id,
        site_name: site_name,
        site_title: site_title,
        repositories: { count: r_count, bytes: r_bytes },
        album_photos: { count: p_count, bytes: p_bytes },
        total_bytes: total_bytes,
        total_mb: (total_bytes.to_f / (1024 * 1024)).round(2)
      }
    end

    @filtered_count = all_usages.size
    @total_bytes = all_usages.sum { |u| u[:total_bytes] }
    @total_mb = (@total_bytes.to_f / (1024 * 1024)).round(2)

    sorted = sort_usages(all_usages, @sort, @direction)
    @total_pages = [(@filtered_count.to_f / @per_page).ceil, 1].max
    @page = [[(params[:page].presence || 1).to_i, 1].max, @total_pages].min
    offset = (@page - 1) * @per_page
    @site_usages = sorted.slice(offset, @per_page) || []
  end

  def purge_expired_trash
    dry_run = params[:dry_run].to_s == 'true'
    stats = Weby::MediaGovernanceService.purge_expired_trashed_repositories!(dry_run: dry_run)
    if dry_run
      flash[:info] = "Simulação: #{stats[:candidates]} arquivo(s) na lixeira há mais de #{Weby::MediaGovernanceService.retention_days} dias."
    else
      flash[:success] = "Limpeza concluída: #{stats[:deleted]} arquivo(s) removido(s), #{stats[:errors]} erro(s)."
    end
    redirect_to admin_media_governance_index_path
  end

  def backfill_shrine
    BackfillShrineDataJob.perform_later
    flash[:info] = 'Backfill Shrine enfileirado em segundo plano (fila media_processing).'
    redirect_to admin_media_governance_index_path
  end

  private

  def sort_column
    ALLOWED_SORT_COLUMNS.include?(params[:sort].to_s) ? params[:sort].to_s : 'total_bytes'
  end

  def sort_direction
    params[:direction].to_s.downcase == 'asc' ? 'asc' : 'desc'
  end

  def sort_usages(rows, column, direction)
    sorted = rows.sort_by do |u|
      case column
      when 'site'
        (u[:site_title].presence || u[:site_name].to_s).downcase
      when 'repositories_count'
        u[:repositories][:count]
      when 'album_photos_count'
        u[:album_photos][:count]
      else
        u[:total_bytes]
      end
    end
    direction == 'desc' ? sorted.reverse : sorted
  end
end
