class PurgeTrashedRepositoriesJob < ApplicationJob
  queue_as :default

  def perform(days = nil, dry_run: false)
    retention = days.present? ? days.to_i : Weby::MediaGovernanceService.retention_days
    Weby::MediaGovernanceService.purge_expired_trashed_repositories!(days: retention, dry_run: dry_run)
  end
end
