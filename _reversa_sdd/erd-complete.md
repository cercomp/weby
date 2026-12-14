# ERD Completo — Weby (37 Tabelas)

> Gerado pelo **Arquiteto** (Reversa v1.3.6) | Fonte: `db/schema.rb` | Confiança: 🟢 CONFIRMADO

## 1. Núcleo Multi-Site, Layout, Auth e Auditoria

```mermaid
erDiagram
    SITES ||--o{ SITES : "parent_id (subsites)"
    SITES ||--o{ SKINS : "has_many"
    SKINS ||--o{ COMPONENTS : "has_many"
    SKINS ||--o{ STYLES : "has_many"
    STYLES ||--o{ STYLES : "style_id (followers)"
    SITES ||--o{ ROLES : "has_many (ou NULL global)"
    ROLES }o--o{ USERS : "roles_users"
    USERS ||--o{ AUTH_SOURCES : "has_many"
    USERS ||--o{ USER_LOGIN_HISTORIES : "has_many"
    USERS ||--o{ NOTIFICATIONS : "has_many"
    LOCALES ||--o{ USERS : "preferencia"
    LOCALES }o--o{ SITES : "locales_sites"
    GROUPINGS }o--o{ SITES : "groupings_sites"
    SITES ||--o{ EXTENSIONS : "has_many"
    SITES ||--o{ ACTIVITY_RECORDS : "has_many"
    USERS ||--o{ ACTIVITY_RECORDS : "has_many"
    SITES ||--o{ VIEWS : "has_many"
    USERS ||--o{ VIEWS : "has_many"

    SITES {
        serial id PK
        string name
        string title
        string domain
        integer parent_id FK
        integer top_banner_id FK
        string status
        boolean restrict_theme
        integer view_count
        jsonb settings
    }
    USERS {
        serial id PK
        string login
        string email UK
        boolean is_admin
        datetime confirmed_at
        datetime locked_at
        jsonb preferences
    }
    ROLES {
        serial id PK
        integer site_id FK
        string name
        text permissions
    }
    SKINS {
        serial id PK
        integer site_id FK
        string theme
        text variables
        boolean active
    }
    COMPONENTS {
        serial id PK
        integer skin_id FK
        string place_holder
        string name
        text settings
        integer position
    }
    ACTIVITY_RECORDS {
        serial id PK
        integer user_id FK
        integer site_id FK
        string controller
        string action
        string loggeable_type
        integer loggeable_id
        jsonb differences
    }
```

---

## 2. Conteúdo CMS, Menus, Repositório e Galeria

```mermaid
erDiagram
    SITES ||--o{ PAGES : "has_many"
    USERS ||--o{ PAGES : "author"
    PAGES ||--o{ PAGE_I18NS : "has_many"
    LOCALES ||--o{ PAGE_I18NS : "has_many"

    SITES ||--o{ MENUS : "has_many"
    MENUS ||--o{ MENU_ITEMS : "has_many"
    MENU_ITEMS ||--o{ MENU_ITEMS : "parent_id (children)"
    MENU_ITEMS ||--o{ MENU_ITEM_I18NS : "has_many"
    LOCALES ||--o{ MENU_ITEM_I18NS : "has_many"

    SITES ||--o{ REPOSITORIES : "has_many"
    USERS ||--o{ REPOSITORIES : "uploader"
    REPOSITORIES ||--o{ POSTS_REPOSITORIES : "polimorfico (Page/News/Event)"

    SITES ||--o{ ALBUMS : "has_many"
    USERS ||--o{ ALBUMS : "author"
    ALBUMS ||--o{ ALBUM_I18NS : "has_many"
    LOCALES ||--o{ ALBUM_I18NS : "has_many"
    ALBUMS ||--o{ ALBUM_PHOTOS : "has_many"
    USERS ||--o{ ALBUM_PHOTOS : "uploader"
    SITES ||--o{ ALBUM_TAGS : "has_many"
    ALBUMS }o--o{ ALBUM_TAGS : "album_tags_albums"

    TAGS ||--o{ TAGGINGS : "polimorfico (acts-as-taggable-on)"

    ALBUMS {
        bigint id PK
        bigint site_id
        bigint user_id
        boolean publish
        string slug
        integer photos_count
        integer view_count
    }
    ALBUM_PHOTOS {
        bigint id PK
        bigint album_id
        bigint user_id
        boolean is_cover
        string image_file_name
        integer position
        string slug
        integer view_count
    }
    REPOSITORIES {
        serial id PK
        integer site_id FK
        bigint user_id FK
        string archive_file_name
        string archive_content_type
        datetime deleted_at
    }
```

---

## 3. Extensões (Rails Engines) e Tabelas Auxiliares

```mermaid
erDiagram
    SITES ||--o{ JOURNAL_NEWS : "own_news"
    USERS ||--o{ JOURNAL_NEWS : "author"
    REPOSITORIES ||--o{ JOURNAL_NEWS : "cover_image"
    JOURNAL_NEWS ||--o{ JOURNAL_NEWS_I18NS : "has_many"
    JOURNAL_NEWS ||--o{ JOURNAL_NEWS_SITES : "compartilhamento"
    SITES ||--o{ JOURNAL_NEWS_SITES : "exibicao"
    SITES ||--o{ JOURNAL_NEWSLETTERS : "assinantes"
    JOURNAL_NEWS ||--o{ JOURNAL_NEWSLETTER_HISTORIES : "disparos"

    SITES ||--o{ CALENDAR_EVENTS : "has_many"
    USERS ||--o{ CALENDAR_EVENTS : "author"
    REPOSITORIES ||--o{ CALENDAR_EVENTS : "image"
    CALENDAR_EVENTS ||--o{ CALENDAR_EVENTS : "parent_event_id (CASCADE)"
    CALENDAR_EVENTS ||--o{ CALENDAR_EVENT_I18NS : "has_many"
    CALENDAR_EVENTS ||--o{ CALENDAR_EVENT_SITES : "compartilhamento"
    SITES ||--o{ CALENDAR_EVENT_SITES : "exibicao"

    SITES ||--o{ STICKER_BANNERS : "own_banners"
    USERS ||--o{ STICKER_BANNERS : "author"
    REPOSITORIES ||--o{ STICKER_BANNERS : "image"
    STICKER_BANNERS ||--o{ STICKER_BANNER_SITES : "compartilhamento"
    SITES ||--o{ STICKER_BANNER_SITES : "exibicao"

    SITES ||--o{ FEEDBACK_GROUPS : "has_many"
    SITES ||--o{ FEEDBACK_MESSAGES : "has_many"
    FEEDBACK_MESSAGES }o--o{ FEEDBACK_GROUPS : "feedback_messages_groups"

    SITES ||--o{ ACADUFG_SETTINGS : "desativado"
```

> Tabelas independentes/infraestrutura também presentes no schema: `settings`, `apps`, `simple_captcha_data`, `active_storage_blobs`, `active_storage_attachments`.
