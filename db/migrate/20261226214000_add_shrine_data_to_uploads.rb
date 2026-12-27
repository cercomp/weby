class AddShrineDataToUploads < ActiveRecord::Migration[8.1]
  def change
    add_column :repositories, :archive_data, :jsonb, default: {}, null: false
    add_column :album_photos, :image_data, :jsonb, default: {}, null: false

    add_index :repositories, :deleted_at, where: 'deleted_at IS NOT NULL', name: 'index_repositories_on_deleted_at_not_null'
  end
end
