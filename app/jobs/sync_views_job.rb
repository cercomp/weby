class SyncViewsJob < ApplicationJob
  queue_as :default

  def perform
    Weby::ViewsSyncService.sync_all!
  end
end
