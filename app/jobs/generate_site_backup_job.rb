class GenerateSiteBackupJob < ApplicationJob
  queue_as :zip_downloads
  retry_on StandardError, wait: :polynomially_longer, attempts: 2

  def perform(site_id, format_type = 'JSON', options = {})
    site = Site.find_by(id: site_id)
    return if site.nil?

    Weby::SiteBackupService.new(site, format_type: format_type, options: options).build_zip!
  end
end
