class CreateShortUrls < ActiveRecord::Migration[8.1]
  def change
    create_table :short_urls do |t|
      t.references :site, null: false, index: true
      t.references :user, null: true, index: true
      t.string :code, limit: 64, null: false
      t.text :target_url, null: false
      t.string :title, limit: 255
      t.integer :clicks_count, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.datetime :expires_at

      t.timestamps
    end

    add_index :short_urls, [:site_id, :code], unique: true
    add_index :short_urls, [:site_id, :active]
    add_index :short_urls, [:site_id, :created_at]
  end
end
