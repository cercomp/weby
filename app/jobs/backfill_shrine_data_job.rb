class BackfillShrineDataJob < ApplicationJob
  queue_as :media_processing

  BATCH_SIZE = 200

  def perform(model_name = 'all')
    stats = { repositories: 0, album_photos: 0 }

    if %w[all Repository].include?(model_name.to_s) && Repository.column_names.include?('archive_data')
      Repository.unscoped.where("archive_data = '{}'::jsonb OR archive_data IS NULL").find_in_batches(batch_size: BATCH_SIZE) do |batch|
        batch.each do |repo|
          stats[:repositories] += 1 if Weby::ShrineBridge.backfill_repository!(repo)
        end
      end
    end

    if %w[all AlbumPhoto].include?(model_name.to_s) && AlbumPhoto.column_names.include?('image_data')
      AlbumPhoto.includes(:album).where("image_data = '{}'::jsonb OR image_data IS NULL").find_in_batches(batch_size: BATCH_SIZE) do |batch|
        batch.each do |photo|
          stats[:album_photos] += 1 if Weby::ShrineBridge.backfill_album_photo!(photo)
        end
      end
    end

    stats
  end
end
