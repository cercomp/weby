class Admin::MediaGovernanceController < ApplicationController
  before_action :require_user
  before_action :is_admin

  def index
    @retention_days = Weby::MediaGovernanceService.retention_days
    @vips_available = Weby::MediaVariantProcessor.vips_available?
    @clamav_available = Weby::AntivirusScanner.available?
    @trashed_expired_count = Repository.unscoped
                                       .where('deleted_at IS NOT NULL AND deleted_at < ?', Time.current - @retention_days.days)
                                       .count

    sites = Site.order(:name).limit(100)
    @site_usages = sites.map do |site|
      Weby::MediaGovernanceService.storage_usage_for_site(site.id).merge(site_name: site.name, site_title: site.title)
    end.sort_by { |u| -u[:total_bytes] }

    @total_bytes = @site_usages.sum { |u| u[:total_bytes] }
    @total_mb = (@total_bytes.to_f / (1024 * 1024)).round(2)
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
end
