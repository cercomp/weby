# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_30_134000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "acadufg_settings", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.integer "programa_id"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["site_id"], name: "index_acadufg_settings_on_site_id"
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.bigint "byte_size", null: false
    t.string "checksum", null: false
    t.datetime "created_at", precision: nil, null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "activity_records", id: :serial, force: :cascade do |t|
    t.integer "user_id"
    t.integer "site_id"
    t.string "browser"
    t.string "ip_address"
    t.string "controller"
    t.string "action"
    t.text "params"
    t.string "note"
    t.integer "loggeable_id"
    t.string "loggeable_type"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "differences", default: {}
    t.index ["site_id"], name: "index_activity_records_on_site_id"
    t.index ["user_id"], name: "index_activity_records_on_user_id"
  end

  create_table "album_i18ns", force: :cascade do |t|
    t.bigint "album_id"
    t.bigint "locale_id"
    t.string "title"
    t.text "text"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["album_id"], name: "index_album_i18ns_on_album_id"
    t.index ["locale_id"], name: "index_album_i18ns_on_locale_id"
  end

  create_table "album_photos", force: :cascade do |t|
    t.bigint "album_id"
    t.bigint "user_id"
    t.boolean "is_cover", default: false
    t.string "image_file_name"
    t.string "image_content_type"
    t.string "image_updated_at"
    t.string "image_fingerprint"
    t.string "title"
    t.text "description"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "position"
    t.string "slug"
    t.integer "view_count"
    t.integer "image_file_size"
    t.jsonb "image_data", default: {}, null: false
    t.index ["album_id"], name: "index_album_photos_on_album_id"
    t.index ["user_id"], name: "index_album_photos_on_user_id"
  end

  create_table "album_tags", force: :cascade do |t|
    t.bigint "site_id"
    t.bigint "user_id"
    t.string "name"
    t.string "slug"
    t.text "description"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["site_id"], name: "index_album_tags_on_site_id"
    t.index ["user_id"], name: "index_album_tags_on_user_id"
  end

  create_table "album_tags_albums", id: false, force: :cascade do |t|
    t.bigint "album_tag_id", null: false
    t.bigint "album_id", null: false
    t.index ["album_id", "album_tag_id"], name: "index_album_tags_albums_on_album_id_and_album_tag_id"
  end

  create_table "albums", force: :cascade do |t|
    t.bigint "site_id"
    t.bigint "user_id"
    t.boolean "publish"
    t.integer "view_count"
    t.integer "photos_count"
    t.string "slug"
    t.string "source"
    t.string "video_url"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["site_id"], name: "index_albums_on_site_id"
    t.index ["user_id"], name: "index_albums_on_user_id"
  end

  create_table "apps", force: :cascade do |t|
    t.string "name"
    t.string "code"
    t.boolean "active", default: true
    t.string "api_token"
    t.string "access_token"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "permissions", default: [], null: false
    t.boolean "all_sites", default: false, null: false
    t.jsonb "allowed_site_ids", default: [], null: false
    t.bigint "created_site_id"
    t.index ["created_site_id"], name: "index_apps_on_created_site_id"
  end

  create_table "auth_sources", id: :serial, force: :cascade do |t|
    t.integer "user_id"
    t.string "source_type"
    t.string "source_login"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "calendar_event_i18ns", id: :serial, force: :cascade do |t|
    t.integer "calendar_event_id"
    t.integer "locale_id"
    t.string "name"
    t.string "place"
    t.text "information"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.boolean "sync_with_parent", default: true
    t.index ["calendar_event_id"], name: "index_calendar_event_i18ns_on_calendar_event_id"
    t.index ["locale_id"], name: "index_calendar_event_i18ns_on_locale_id"
  end

  create_table "calendar_event_sites", id: :serial, force: :cascade do |t|
    t.integer "calendar_event_id"
    t.integer "site_id"
    t.integer "position"
    t.boolean "front", default: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["calendar_event_id", "site_id"], name: "index_calendar_event_sites_on_calendar_event_id_and_site_id", unique: true
    t.index ["calendar_event_id"], name: "index_calendar_event_sites_on_calendar_event_id"
    t.index ["site_id"], name: "index_calendar_event_sites_on_site_id"
  end

  create_table "calendar_events", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.integer "repository_id"
    t.integer "user_id"
    t.datetime "begin_at", precision: nil
    t.datetime "end_at", precision: nil
    t.string "email"
    t.string "url"
    t.string "kind"
    t.datetime "deleted_at", precision: nil
    t.integer "view_count", default: 0
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "slug"
    t.string "text_type"
    t.integer "parent_event_id"
    t.boolean "shared", default: false
    t.text "sync_fields", default: ""
    t.index ["parent_event_id"], name: "index_calendar_events_on_parent_event_id"
    t.index ["repository_id"], name: "index_calendar_events_on_repository_id"
    t.index ["shared"], name: "index_calendar_events_on_shared"
    t.index ["site_id"], name: "index_calendar_events_on_site_id"
    t.index ["user_id"], name: "index_calendar_events_on_user_id"
  end

  create_table "components", id: :serial, force: :cascade do |t|
    t.string "place_holder"
    t.text "settings"
    t.string "name"
    t.integer "position"
    t.boolean "publish", default: true
    t.integer "visibility", default: 0
    t.string "alias"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "skin_id"
    t.index ["skin_id"], name: "index_components_on_skin_id"
  end

  create_table "error_logs", force: :cascade do |t|
    t.string "error_code", null: false
    t.string "request_id"
    t.integer "site_id"
    t.integer "user_id"
    t.string "exception_class", null: false
    t.text "message"
    t.text "backtrace"
    t.string "http_method"
    t.text "url"
    t.text "params"
    t.string "ip_address"
    t.text "user_agent"
    t.string "hostname"
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_error_logs_on_created_at"
    t.index ["error_code"], name: "index_error_logs_on_error_code", unique: true
    t.index ["exception_class"], name: "index_error_logs_on_exception_class"
    t.index ["request_id"], name: "index_error_logs_on_request_id"
    t.index ["site_id"], name: "index_error_logs_on_site_id"
    t.index ["user_id"], name: "index_error_logs_on_user_id"
  end

  create_table "extensions", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.string "name"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "settings", default: {}
    t.index ["site_id"], name: "index_extensions_on_site_id"
  end

  create_table "feedback_groups", id: :serial, force: :cascade do |t|
    t.string "name"
    t.integer "site_id"
    t.text "emails"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "position"
    t.index ["site_id"], name: "index_groups_on_site_id"
  end

  create_table "feedback_messages", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "email"
    t.string "subject"
    t.text "message"
    t.integer "site_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "read_status", default: false
    t.index ["site_id"], name: "index_feedbacks_on_site_id"
  end

  create_table "feedback_messages_groups", id: false, force: :cascade do |t|
    t.integer "message_id"
    t.integer "group_id"
    t.index ["group_id"], name: "index_feedbacks_groups_on_group_id"
    t.index ["message_id"], name: "index_feedbacks_groups_on_feedback_id"
  end

  create_table "groupings", id: :serial, force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "hidden", default: false
  end

  create_table "groupings_sites", id: :serial, force: :cascade do |t|
    t.integer "grouping_id"
    t.integer "site_id"
    t.index ["grouping_id"], name: "index_groupings_sites_on_grouping_id"
    t.index ["site_id"], name: "index_groupings_sites_on_site_id"
  end

  create_table "journal_news", id: :serial, force: :cascade do |t|
    t.datetime "date_begin_at", precision: nil
    t.datetime "date_end_at", precision: nil
    t.string "status"
    t.integer "user_id"
    t.string "url"
    t.integer "site_id"
    t.string "source"
    t.string "local"
    t.integer "repository_id"
    t.boolean "front", default: false
    t.integer "position"
    t.integer "view_count", default: 0
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "deleted_at", precision: nil
    t.string "slug"
    t.string "text_type"
    t.index ["repository_id"], name: "index_journal_news_on_repository_id"
    t.index ["site_id"], name: "index_journal_news_on_site_id"
    t.index ["user_id"], name: "index_journal_news_on_user_id"
  end

  create_table "journal_news_i18ns", id: :serial, force: :cascade do |t|
    t.integer "journal_news_id"
    t.integer "locale_id"
    t.string "title"
    t.text "summary"
    t.text "text"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["journal_news_id"], name: "index_journal_news_i18ns_on_journal_news_id"
    t.index ["locale_id"], name: "index_journal_news_i18ns_on_locale_id"
  end

  create_table "journal_news_sites", id: :serial, force: :cascade do |t|
    t.integer "journal_news_id", null: false
    t.integer "site_id", null: false
    t.integer "position"
    t.boolean "front", default: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["journal_news_id", "site_id"], name: "index_journal_news_sites_on_journal_news_id_and_site_id"
    t.index ["site_id", "front", "position", "id"], name: "index_journal_news_sites_on_site_front_position_id", order: { position: :desc, id: :desc }
  end

  create_table "journal_newsletter_histories", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.integer "news_id"
    t.integer "user_id"
    t.text "emails"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "journal_newsletters", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.string "group"
    t.string "email"
    t.string "token"
    t.boolean "confirm"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "locales", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "flag"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "locales_sites", id: false, force: :cascade do |t|
    t.integer "locale_id"
    t.integer "site_id"
    t.index ["locale_id"], name: "index_locales_sites_on_locale_id"
    t.index ["site_id"], name: "index_locales_sites_on_site_id"
  end

  create_table "menu_item_i18ns", id: :serial, force: :cascade do |t|
    t.integer "menu_item_id"
    t.integer "locale_id"
    t.string "title"
    t.text "description"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["locale_id"], name: "index_menu_item_i18ns_on_locale_id"
    t.index ["menu_item_id"], name: "index_menu_item_i18ns_on_menu_item_id"
  end

  create_table "menu_items", id: :serial, force: :cascade do |t|
    t.integer "menu_id"
    t.boolean "separator", default: false
    t.integer "target_id"
    t.string "target_type"
    t.string "url"
    t.integer "parent_id"
    t.integer "position", default: 0
    t.boolean "new_tab", default: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "html_class"
    t.boolean "publish", default: true
    t.index ["menu_id"], name: "index_menu_items_on_menu_id"
    t.index ["parent_id"], name: "index_menu_items_on_parent_id"
    t.index ["target_id"], name: "index_menu_items_on_target_id"
  end

  create_table "menus", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.string "name"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "position", default: 0
    t.index ["site_id"], name: "index_menus_on_site_id"
  end

  create_table "notifications", id: :serial, force: :cascade do |t|
    t.string "title"
    t.text "body"
    t.integer "user_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "page_i18ns", id: :serial, force: :cascade do |t|
    t.integer "page_id"
    t.integer "locale_id"
    t.string "title"
    t.text "text"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["locale_id"], name: "index_page_i18ns_on_locale_id"
    t.index ["page_id"], name: "index_page_i18ns_on_page_id"
  end

  create_table "pages", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.integer "user_id"
    t.boolean "publish", default: false
    t.datetime "deleted_at", precision: nil
    t.integer "view_count"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "slug"
    t.string "text_type"
    t.index ["site_id"], name: "index_pages_on_site_id"
    t.index ["user_id"], name: "index_pages_on_user_id"
  end

  create_table "posts_repositories", id: :serial, force: :cascade do |t|
    t.integer "post_id"
    t.integer "repository_id"
    t.string "post_type"
    t.index ["post_id"], name: "index_posts_repositories_on_post_id"
    t.index ["repository_id"], name: "index_posts_repositories_on_repository_id"
  end

  create_table "repositories", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.string "archive_file_name"
    t.string "archive_content_type"
    t.integer "archive_file_size"
    t.datetime "archive_updated_at", precision: nil
    t.text "description"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "deleted_at", precision: nil
    t.string "archive_fingerprint"
    t.string "title"
    t.string "legend"
    t.bigint "user_id"
    t.jsonb "archive_data", default: {}, null: false
    t.index ["deleted_at"], name: "index_repositories_on_deleted_at_not_null", where: "(deleted_at IS NOT NULL)"
    t.index ["site_id"], name: "index_repositories_on_site_id"
    t.index ["user_id"], name: "index_repositories_on_user_id"
  end

  create_table "roles", id: :serial, force: :cascade do |t|
    t.string "name"
    t.integer "site_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "permissions"
    t.index ["site_id"], name: "index_roles_on_site_id"
  end

  create_table "roles_users", id: false, force: :cascade do |t|
    t.integer "role_id"
    t.integer "user_id"
    t.index ["role_id", "user_id"], name: "index_roles_users_on_role_id_and_user_id", unique: true
    t.index ["role_id"], name: "index_roles_users_on_role_id"
    t.index ["user_id"], name: "index_roles_users_on_user_id"
  end

  create_table "settings", id: :serial, force: :cascade do |t|
    t.string "name"
    t.text "value"
    t.text "description"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "group"
  end

  create_table "short_urls", force: :cascade do |t|
    t.bigint "site_id", null: false
    t.bigint "user_id"
    t.string "code", limit: 64, null: false
    t.text "target_url", null: false
    t.string "title", limit: 255
    t.integer "clicks_count", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["site_id", "active"], name: "index_short_urls_on_site_id_and_active"
    t.index ["site_id", "code"], name: "index_short_urls_on_site_id_and_code", unique: true
    t.index ["site_id", "created_at"], name: "index_short_urls_on_site_id_and_created_at"
    t.index ["site_id"], name: "index_short_urls_on_site_id"
    t.index ["user_id"], name: "index_short_urls_on_user_id"
  end

  create_table "simple_captcha_data", id: :serial, force: :cascade do |t|
    t.string "key", limit: 40
    t.string "value", limit: 6
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["key"], name: "idx_key"
  end

  create_table "sites", id: :serial, force: :cascade do |t|
    t.string "name"
    t.string "url"
    t.text "description"
    t.integer "body_width"
    t.text "footer"
    t.string "theme"
    t.boolean "show_pages_author", default: false
    t.string "per_page", default: "5, 15, 30, 50, 100"
    t.integer "per_page_default", default: 25
    t.boolean "menu_dropdown", default: false
    t.string "title", limit: 50
    t.integer "parent_id"
    t.integer "view_count", default: 0
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "top_banner_id"
    t.integer "top_banner_width"
    t.integer "top_banner_height"
    t.string "domain"
    t.text "head_html"
    t.string "status", default: "active"
    t.boolean "restrict_theme", default: false
    t.jsonb "settings", default: {}
    t.string "google_analytics"
    t.boolean "show_pages_created_at", default: false
    t.boolean "show_pages_updated_at", default: false
    t.index ["parent_id"], name: "index_sites_on_parent_id"
    t.index ["status"], name: "index_sites_on_status"
    t.index ["top_banner_id"], name: "index_sites_on_top_banner_id"
  end

  create_table "skins", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.string "theme"
    t.string "name"
    t.text "variables"
    t.boolean "active", default: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["site_id"], name: "index_skins_on_site_id"
  end

  create_table "sticker_banner_sites", id: :serial, force: :cascade do |t|
    t.integer "sticker_banner_id", null: false
    t.integer "site_id", null: false
    t.integer "position"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["sticker_banner_id", "site_id"], name: "index_sticker_banner_sites_on_sticker_banner_id_and_site_id"
  end

  create_table "sticker_banners", id: :serial, force: :cascade do |t|
    t.datetime "date_begin_at", precision: nil
    t.datetime "date_end_at", precision: nil
    t.string "title"
    t.text "text"
    t.string "url"
    t.integer "width"
    t.integer "height"
    t.boolean "hide", default: false
    t.integer "repository_id"
    t.integer "user_id"
    t.string "size"
    t.boolean "publish", default: false
    t.integer "site_id"
    t.integer "position"
    t.integer "target_id"
    t.boolean "new_tab", default: false
    t.integer "click_count", default: 0
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "target_type"
    t.boolean "shareable", default: false
    t.index ["repository_id"], name: "index_banners_on_repository_id"
    t.index ["site_id"], name: "index_banners_on_site_id"
    t.index ["target_id"], name: "index_banners_on_page_id"
    t.index ["user_id"], name: "index_banners_on_user_id"
  end

  create_table "styles", id: :serial, force: :cascade do |t|
    t.string "name"
    t.text "css"
    t.boolean "publish", default: true
    t.integer "position", default: 0
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "style_id"
    t.integer "skin_id"
    t.index ["skin_id"], name: "index_styles_on_skin_id"
    t.index ["style_id"], name: "index_styles_on_style_id"
  end

  create_table "taggings", id: :serial, force: :cascade do |t|
    t.integer "tag_id"
    t.integer "taggable_id"
    t.string "taggable_type"
    t.integer "tagger_id"
    t.string "tagger_type"
    t.string "context", limit: 128
    t.datetime "created_at", precision: nil
    t.index ["context"], name: "index_taggings_on_context"
    t.index ["tag_id", "taggable_id", "taggable_type", "context", "tagger_id", "tagger_type"], name: "taggings_idx", unique: true
    t.index ["tag_id"], name: "index_taggings_on_tag_id"
    t.index ["taggable_id", "taggable_type", "context"], name: "taggings_taggable_context_idx"
    t.index ["taggable_id", "taggable_type", "tagger_id", "context"], name: "taggings_idy"
    t.index ["taggable_id"], name: "index_taggings_on_taggable_id"
    t.index ["taggable_type"], name: "index_taggings_on_taggable_type"
    t.index ["tagger_id", "tagger_type"], name: "index_taggings_on_tagger_id_and_tagger_type"
    t.index ["tagger_id"], name: "index_taggings_on_tagger_id"
  end

  create_table "tags", id: :serial, force: :cascade do |t|
    t.string "name"
    t.integer "taggings_count", default: 0
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "user_login_histories", id: :serial, force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "login_ip"
    t.string "browser"
    t.string "platform"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["user_id"], name: "index_user_login_histories_on_user_id"
  end

  create_table "users", id: :serial, force: :cascade do |t|
    t.string "login"
    t.string "email"
    t.string "encrypted_password"
    t.string "password_salt"
    t.integer "sign_in_count", default: 0
    t.integer "failed_attempts", default: 0
    t.datetime "current_sign_in_at", precision: nil
    t.datetime "last_sign_in_at", precision: nil
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.boolean "is_admin", default: false
    t.string "first_name"
    t.string "last_name"
    t.string "phone"
    t.string "mobile"
    t.integer "locale_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "unread_notifications"
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at", precision: nil
    t.datetime "remember_created_at", precision: nil
    t.string "confirmation_token"
    t.datetime "confirmed_at", precision: nil
    t.datetime "confirmation_sent_at", precision: nil
    t.string "unconfirmed_email"
    t.string "unlock_token"
    t.datetime "locked_at", precision: nil
    t.jsonb "preferences", default: {}
    t.index ["confirmation_token"], name: "index_users_on_confirmation_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["locale_id"], name: "index_users_on_locale_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["unlock_token"], name: "index_users_on_unlock_token", unique: true
  end

  create_table "views", id: :serial, force: :cascade do |t|
    t.integer "site_id"
    t.integer "viewable_id"
    t.string "viewable_type"
    t.integer "user_id"
    t.string "request_path"
    t.text "user_agent"
    t.string "session_hash"
    t.string "ip_address"
    t.string "referer"
    t.string "query_string"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["created_at", "site_id"], name: "index_views_on_created_at_and_site_id"
    t.index ["created_at"], name: "index_views_on_created_at"
    t.index ["ip_address"], name: "index_views_on_ip_address"
    t.index ["session_hash"], name: "index_views_on_session_hash"
    t.index ["site_id"], name: "index_views_on_site_id"
    t.index ["user_id"], name: "index_views_on_user_id"
  end

  add_foreign_key "acadufg_settings", "sites"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "activity_records", "sites", name: "activity_records_site_id_fk"
  add_foreign_key "activity_records", "users", name: "activity_records_user_id_fk"
  add_foreign_key "album_tags", "sites"
  add_foreign_key "album_tags", "users"
  add_foreign_key "calendar_event_i18ns", "calendar_events", name: "calendar_event_i18ns_calendar_event_id_fk"
  add_foreign_key "calendar_event_i18ns", "locales", name: "calendar_event_i18ns_locale_id_fk"
  add_foreign_key "calendar_events", "calendar_events", column: "parent_event_id", on_delete: :cascade
  add_foreign_key "calendar_events", "repositories", name: "calendar_events_repository_id_fk"
  add_foreign_key "calendar_events", "sites", name: "calendar_events_site_id_fk"
  add_foreign_key "calendar_events", "users", name: "calendar_events_user_id_fk"
  add_foreign_key "extensions", "sites", name: "extension_sites_site_id_fk"
  add_foreign_key "feedback_groups", "sites", name: "groups_site_id_fk"
  add_foreign_key "feedback_messages", "sites", name: "feedbacks_site_id_fk"
  add_foreign_key "feedback_messages_groups", "feedback_groups", column: "group_id", name: "feedbacks_groups_group_id_fk"
  add_foreign_key "feedback_messages_groups", "feedback_messages", column: "message_id", name: "feedbacks_groups_feedback_id_fk"
  add_foreign_key "groupings_sites", "groupings", name: "groupings_sites_grouping_id_fk"
  add_foreign_key "groupings_sites", "sites", name: "groupings_sites_site_id_fk"
  add_foreign_key "journal_news", "repositories", name: "pages_repository_id_fk"
  add_foreign_key "journal_news", "sites", name: "pages_site_id_fk"
  add_foreign_key "journal_news", "users", name: "pages_author_id_fk"
  add_foreign_key "journal_news_i18ns", "journal_news", name: "page_i18ns_page_id_fk"
  add_foreign_key "journal_news_i18ns", "locales", name: "page_i18ns_locale_id_fk"
  add_foreign_key "locales_sites", "locales", name: "locales_sites_locale_id_fk"
  add_foreign_key "locales_sites", "sites", name: "locales_sites_site_id_fk"
  add_foreign_key "menu_item_i18ns", "locales", name: "menu_item_i18ns_locale_id_fk"
  add_foreign_key "menu_item_i18ns", "menu_items", name: "menu_item_i18ns_menu_item_id_fk"
  add_foreign_key "menu_items", "menu_items", column: "parent_id", name: "menu_items_parent_id_fk"
  add_foreign_key "menu_items", "menus", name: "menu_items_menu_id_fk"
  add_foreign_key "menus", "sites", name: "menus_site_id_fk"
  add_foreign_key "notifications", "users", name: "notifications_user_id_fk"
  add_foreign_key "posts_repositories", "repositories", name: "pages_repositories_repository_id_fk"
  add_foreign_key "repositories", "sites", name: "repositories_site_id_fk"
  add_foreign_key "repositories", "users"
  add_foreign_key "roles", "sites", name: "roles_site_id_fk"
  add_foreign_key "roles_users", "roles", name: "roles_users_role_id_fk"
  add_foreign_key "roles_users", "users", name: "roles_users_user_id_fk"
  add_foreign_key "sites", "repositories", column: "top_banner_id", name: "sites_top_banner_id_fk"
  add_foreign_key "sites", "sites", column: "parent_id", name: "sites_parent_id_fk"
  add_foreign_key "sticker_banners", "repositories", name: "banners_repository_id_fk"
  add_foreign_key "sticker_banners", "sites", name: "banners_site_id_fk"
  add_foreign_key "sticker_banners", "users", name: "banners_user_id_fk"
  add_foreign_key "styles", "styles", name: "styles_style_id_fk"
  add_foreign_key "user_login_histories", "users", name: "user_login_histories_user_id_fk"
  add_foreign_key "users", "locales", name: "users_locale_id_fk"
  add_foreign_key "views", "sites", name: "views_site_id_fk"
  add_foreign_key "views", "users", name: "views_user_id_fk"
end
