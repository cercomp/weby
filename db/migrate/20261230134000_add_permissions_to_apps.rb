# frozen_string_literal: true

class AddPermissionsToApps < ActiveRecord::Migration[8.1]
  LEGACY_ALL_PERMISSIONS = %w[
    sites:index
    sites:show
    sites:create
    sites:update
    sites:destroy
    components:index
    components:update
    users:find
    locales:index
    themes:index
    groupings:index
    pages:create
    pages:update
    news:create
    news:update
    events:create
    events:update
    banners:create
    banners:update
    menu_items:create
    menu_items:update
  ].freeze

  def up
    change_column_default :apps, :active, from: nil, to: true

    add_column :apps, :permissions, :jsonb, default: [], null: false unless column_exists?(:apps, :permissions)
    add_column :apps, :all_sites, :boolean, default: false, null: false unless column_exists?(:apps, :all_sites)
    add_column :apps, :allowed_site_ids, :jsonb, default: [], null: false unless column_exists?(:apps, :allowed_site_ids)
    add_column :apps, :created_site_id, :bigint unless column_exists?(:apps, :created_site_id)
    add_index :apps, :created_site_id unless index_exists?(:apps, :created_site_id)

    # Backfill existing apps so legacy integrations keep full access without regression.
    execute <<~SQL.squish
      UPDATE apps
      SET active = COALESCE(active, TRUE),
          all_sites = TRUE,
          permissions = '#{LEGACY_ALL_PERMISSIONS.to_json}'::jsonb
    SQL
  end

  def down
    remove_index :apps, :created_site_id if index_exists?(:apps, :created_site_id)
    remove_column :apps, :created_site_id if column_exists?(:apps, :created_site_id)
    remove_column :apps, :allowed_site_ids if column_exists?(:apps, :allowed_site_ids)
    remove_column :apps, :all_sites if column_exists?(:apps, :all_sites)
    remove_column :apps, :permissions if column_exists?(:apps, :permissions)
    change_column_default :apps, :active, from: true, to: nil
  end
end
