# Dicionário de Dados — Weby

> Gerado pelo **Arqueólogo** (Reversa v1.3.6) em `2026-12-05`
> Fonte: `db/schema.rb` (PostgreSQL, `ActiveRecord::Schema[8.1]`, versão `2026_11_25_153000`) — 🟢 CONFIRMADO (inspeção estática de schema, sem acesso a dados reais).

---

## Resumo do Schema

- **Total de tabelas:** 37 (Core Multi-Site & CMS: 22 | Galeria: 4 | Engines: 11)
- **Total de Foreign Keys declaradas:** 48
- **Padrão I18n:** tabelas sufixadas com `_i18ns` (`page_i18ns`, `album_i18ns`, `menu_item_i18ns`, `journal_news_i18ns`, `calendar_event_i18ns`) vinculadas a `locales`.
- **Padrão Soft-Delete:** coluna `deleted_at` (timestamp) presente em `pages`, `repositories`, `journal_news` e `calendar_events`.

---

## 1. Multi-Site Core & Configuração

### `sites`
Entidade raiz do multi-tenancy (portais principais e subsites).

| Campo | Tipo | Obrigatório | Default | Descrição / Regras |
|-------|------|-------------|---------|---------------------|
| `id` | `serial` (PK) | Sim | — | Identificador do site |
| `name` | `string` | Sim | — | Subdomínio/slug (`/\A[a-z0-9_\-]+\z/`, único por `parent_id`) |
| `title` | `string(50)` | Sim | — | Título exibido do portal |
| `url` | `string` | Não | — | URL calculada automaticamente no `before_save` |
| `domain` | `string` | Não | — | Domínio externo customizado (ex.: `portal.org.br`) |
| `parent_id` | `integer` (FK → `sites.id`) | Não | `NULL` | Site pai (quando é subsite) |
| `top_banner_id` | `integer` (FK → `repositories.id`) | Não | `NULL` | Banner de topo |
| `top_banner_width` / `height` | `integer` | Não | `NULL` | Dimensões do banner de topo |
| `description` / `footer` / `head_html` | `text` | Não | `NULL` | Metadados HTML/descrição |
| `theme` | `string` | Não | `NULL` | Coluna legada (tema atual vem da `Skin` ativa) |
| `body_width` | `integer` | Não | `NULL` | Largura do container principal |
| `per_page` | `string` | Sim | `"5, 15, 30, 50, 100"` | Opções de paginação |
| `per_page_default` | `integer` | Não | `25` | Itens por página padrão |
| `menu_dropdown` | `boolean` | Não | `false` | Habilita menu dropdown |
| `show_pages_author` / `created_at` / `updated_at` | `boolean` | Não | `false` | Flags de exibição de metadados nas páginas |
| `restrict_theme` | `boolean` | Não | `false` | Bloqueia edição de skins até para admins locais |
| `status` | `string` | Não | `"active"` | Estado do site (`active` / `inactive`), indexado |
| `view_count` | `integer` | Não | `0` | Contador acumulado de acessos |
| `settings` | `jsonb` | Não | `{}` | Configurações dinâmicas (compartilhamento social, comentários FB) |
| `google_analytics` | `string` | Não | `NULL` | Código UA-* ou snippet customizado |

### `skins`, `styles`, `components`
| Tabela | Campos Principais | FKs / Índices | Observações |
|--------|-------------------|---------------|-------------|
| `skins` | `id`, `site_id`, `theme`, `name`, `variables` (`text`), `active` (`boolean`, default `false`) | `index_skins_on_site_id` | `variables` gravado em JSON canônico e lido sem `eval()` via `Weby::SafeHashSerializer` (retrocompatível com Ruby Hash legado via AST `Ripper.sexp`). |
| `styles` | `id`, `skin_id`, `style_id` (self-FK), `name`, `css` (`text`), `publish` (`true`), `position` (`0`) | FK `styles.style_id → styles.id` | Quando `style_id` preenchido, herda `css`/`name` do estilo seguido. |
| `components` | `id`, `skin_id`, `place_holder`, `name`, `alias`, `settings` (`text`), `position`, `publish` (`true`), `visibility` (`0`) | `index_components_on_skin_id` | `place_holder` numérico indica filho de um `components_group`. `settings` gravado em JSON canônico e lido sem `eval()` via `Weby::SafeHashSerializer`. |

### `locales`, `locales_sites`, `groupings`, `groupings_sites`, `settings`, `apps`, `notifications`
| Tabela | Campos Principais | FKs / Índices | Observações |
|--------|-------------------|---------------|-------------|
| `locales` | `id`, `name`, `flag` | — | Idiomas disponíveis (`pt-BR`, `en`, `es`, etc.) |
| `locales_sites` | `locale_id`, `site_id` (sem PK) | FKs para `locales` e `sites` | Todo `Site` exige ao menos 1 locale (`at_least_one_locale`). |
| `groupings` | `id`, `name`, `hidden` (`boolean`, default `false`) | — | Categorização de portais no catálogo global; `hidden: true` oculta do `Site.visible`. |
| `groupings_sites` | `id`, `grouping_id`, `site_id` | FKs para `groupings` e `sites` | Junção N:N |
| `settings` | `id`, `name`, `value` (`text`), `description`, `group` | — | Parâmetros globais dinâmicos (`Weby::Settings::*`: Weby, Ldap, Cafe, AssetHost, etc.). |
| `apps` | `id`, `name`, `code`, `active` (`boolean`), `api_token`, `access_token` | — | Credenciais de clientes externos da API REST v1. |
| `notifications` | `id`, `title`, `body` (`text`), `user_id` | FK `user_id → users.id` | Comunicados globais; leitura rastreada em `users.unread_notifications` (CSV de IDs). |

### `activity_records` e `views`
| Tabela | Campos Principais | FKs / Índices | Observações |
|--------|-------------------|---------------|-------------|
| `activity_records` | `id`, `user_id`, `site_id`, `browser`, `ip_address`, `controller`, `action`, `params` (`text`), `note`, `loggeable_id`, `loggeable_type`, `differences` (`jsonb`, default `{}`) | FKs para `sites` e `users` | Log de auditoria polimórfico com diffs estruturados. |
| `views` | `id`, `site_id`, `viewable_id`, `viewable_type`, `user_id`, `request_path`, `user_agent`, `session_hash`, `ip_address`, `referer`, `query_string` | FKs para `sites` e `users`; índices em `(created_at, site_id)`, `ip_address`, `session_hash` | Tabela histórica de estatísticas detalhadas (atualmente a contagem em runtime usa Redis + `view_count` nas entidades). |

---

## 2. Autenticação e Autorização (RBAC)

### `users`
| Campo | Tipo | Obrigatório | Default | Descrição |
|-------|------|-------------|---------|-----------|
| `id` | `serial` (PK) | Sim | — | Identificador do usuário |
| `login` | `string` | Sim | — | Login único (case-insensitive, `/\A[a-z\d_\-\.@]+\z/i`) |
| `email` | `string` | Sim | — | E-mail único (normalizado em minúsculas), índice unique |
| `encrypted_password` / `password_salt` | `string` | Sim (create) | — | Hash BCrypt (Devise) ou legado Authlogic SHA512+salt |
| `is_admin` | `boolean` | Não | `false` | Flag de superadministrador global |
| `first_name` / `last_name` | `string` | Sim | — | Nome completo |
| `phone` / `mobile` | `string` | Não | `NULL` | Contatos |
| `locale_id` | `integer` (FK → `locales.id`) | Não | `NULL` | Idioma preferencial no painel admin |
| `sign_in_count` / `failed_attempts` | `integer` | Não | `0` | Trackable / Lockable Devise |
| `current_sign_in_at` / `last_sign_in_at` / `*_ip` | `datetime` / `string` | Não | `NULL` | Rastreamento de sessão Devise |
| `reset_password_token`, `confirmation_token`, `unlock_token` | `string` | Não | `NULL` | Tokens Devise (índices unique) |
| `confirmed_at` / `locked_at` / `remember_created_at` | `datetime` | Não | `NULL` | Ciclo de vida Devise |
| `unread_notifications` | `string` | Não | `NULL` | Lista separada por vírgula de IDs de `notifications` |
| `preferences` | `jsonb` | Não | `{}` | Preferências de UI (ex.: `contrast`) |

### `roles`, `roles_users`, `auth_sources`, `user_login_histories`, `simple_captcha_data`
| Tabela | Campos Principais | FKs / Índices | Observações |
|--------|-------------------|---------------|-------------|
| `roles` | `id`, `name`, `site_id`, `permissions` (`text`) | FK `site_id → sites.id` | `site_id IS NULL` = papel global; `permissions == 'Admin'` = admin local; demais gravados em JSON canônico e lidos sem `eval()` via `Weby::SafeHashSerializer`. |
| `roles_users` | `role_id`, `user_id` (sem PK) | FKs + unique `(role_id, user_id)` | Associação N:N entre usuários e papéis. |
| `auth_sources` | `id`, `user_id`, `source_type`, `source_login` | — (sem FK no schema!) | Vínculo LDAP (`ldap`) ou token temporário Shibboleth (`shibboleth`). |
| `user_login_histories` | `id`, `user_id` (`NOT NULL`), `login_ip`, `browser`, `platform` | FK `user_id → users.id` | Histórico de logins gravado em `SessionsController`. |
| `simple_captcha_data` | `id`, `key(40)`, `value(6)` | `idx_key` | Desafios temporários do SimpleCaptcha. |

---

## 3. Conteúdo Core (Páginas, Menus, Repositório, Tags)

| Tabela | Campos Principais | FKs / Índices | Observações |
|--------|-------------------|---------------|-------------|
| `pages` | `id`, `site_id`, `user_id`, `publish` (`false`), `deleted_at`, `view_count`, `slug`, `text_type` | Índices em `site_id`, `user_id` (sem FK declarada) | Conteúdo estático multi-idioma com lixeira e slug. |
| `page_i18ns` | `id`, `page_id`, `locale_id`, `title`, `text` | Índices em `page_id`, `locale_id` | Traduções de `pages`. |
| `menus` | `id`, `site_id`, `name`, `position` (`0`) | FK `site_id → sites.id` | Agrupadores de navegação do site. |
| `menu_items` | `id`, `menu_id`, `parent_id`, `target_id`, `target_type`, `url`, `separator` (`false`), `position` (`0`), `new_tab` (`false`), `html_class`, `publish` (`true`) | FKs para `menus` e `menu_items.parent_id` | Árvore hierárquica com destino polimórfico. |
| `menu_item_i18ns` | `id`, `menu_item_id`, `locale_id`, `title`, `description` | FKs para `menu_items` e `locales` | Traduções de itens de menu. |
| `repositories` | `id`, `site_id`, `user_id` (`bigint`), `archive_file_name`, `archive_content_type`, `archive_file_size`, `archive_updated_at`, `archive_fingerprint`, `description`, `title`, `legend`, `deleted_at` | FKs para `sites` e `users` | Biblioteca de mídia (Paperclip, 5 estilos, soft-delete). |
| `posts_repositories` | `id`, `post_id`, `post_type`, `repository_id` | FK `repository_id → repositories.id` | Anexos polimórficos para `Page`, `Journal::News` e `Calendar::Event`. |
| `tags` / `taggings` | `tags(id, name UNIQUE, taggings_count)`, `taggings(tag_id, taggable_id, taggable_type, tagger_id, tagger_type, context)` | Índices compostos `acts-as-taggable-on` | Categorias compartilhadas por notícias, eventos, banners e álbuns. |
| `active_storage_blobs` / `active_storage_attachments` | Estrutura padrão ActiveStorage Rails | FK `blob_id` + unique attachment | Tabelas presentes no schema, mas uploads em uso continuam no Paperclip. |

---

## 4. Galeria de Álbuns (`albums_gallery`)

| Tabela | Campos Principais | FKs / Índices | Observações |
|--------|-------------------|---------------|-------------|
| `albums` | `id`, `site_id`, `user_id`, `publish`, `view_count`, `photos_count`, `slug`, `source`, `video_url` | Índices em `site_id`, `user_id` (sem FK no schema) | Álbuns fotográficos; `photos_count` atualizado por callback. |
| `album_i18ns` | `id`, `album_id`, `locale_id`, `title`, `text` | Índices em `album_id`, `locale_id` | Traduções de título e descrição do álbum. |
| `album_photos` | `id`, `album_id`, `user_id`, `is_cover` (`false`), `image_file_name`, `image_content_type`, `image_file_size`, `image_updated_at` (`string`), `image_fingerprint`, `title`, `description`, `position`, `slug`, `view_count` | Índices em `album_id`, `user_id` (sem FK no schema) | Fotos com Paperclip (`o`, `t`, `f`), `is_cover` exclusivo por álbum, `view_count` via Redis/DB. |
| `album_tags` / `album_tags_albums` | `album_tags(id, site_id, user_id, name, slug, description)`, `album_tags_albums(album_tag_id, album_id)` | FKs de `album_tags` para `sites`/`users` | Taxonomia específica de tipos de álbum por site. |

---

## 5. Extensões (Rails Engines)

| Tabela | Engine | Campos Principais | FKs / Observações |
|--------|--------|-------------------|-------------------|
| `extensions` | Core | `id`, `site_id`, `name`, `settings` (`jsonb`, `{}`) | FK `sites`. Controla quais extensões estão ativas em cada site. |
| `journal_news` | `journal` | `id`, `site_id`, `user_id`, `repository_id`, `status` (`draft`/`review`/`published`), `date_begin_at`, `date_end_at`, `url`, `source`, `local`, `front` (`false`), `position`, `view_count` (`0`), `deleted_at`, `slug`, `text_type` | FKs para `sites`, `users`, `repositories`. |
| `journal_news_i18ns` | `journal` | `id`, `journal_news_id`, `locale_id`, `title`, `summary`, `text` | FKs para `journal_news`, `locales`. |
| `journal_news_sites` | `journal` | `id`, `journal_news_id`, `site_id`, `position`, `front` (`false`) | Compartilhamento de notícias entre sites e ordenação de capa. |
| `journal_newsletters` | `journal` | `id`, `site_id`, `group`, `email`, `token`, `confirm` (`boolean`) | Assinantes de boletim com opt-in por token. |
| `journal_newsletter_histories` | `journal` | `id`, `site_id`, `news_id`, `user_id`, `emails` (`text`) | Registro de disparos de newsletter. |
| `calendar_events` | `calendar` | `id`, `site_id`, `user_id`, `repository_id`, `begin_at`, `end_at`, `email`, `url`, `kind`, `deleted_at`, `view_count` (`0`), `slug`, `text_type`, `parent_event_id`, `shared` (`false`), `sync_fields` (`text`, lido via `YAML.safe_load`) | FKs para `sites`, `users`, `repositories` e self-FK `parent_event_id` (`ON DELETE CASCADE`). |
| `calendar_event_i18ns` | `calendar` | `id`, `calendar_event_id`, `locale_id`, `name`, `place`, `information`, `sync_with_parent` (`true`) | FKs para `calendar_events`, `locales`. |
| `calendar_event_sites` | `calendar` | `id`, `calendar_event_id`, `site_id`, `position`, `front` (`false`) | Índice unique `(calendar_event_id, site_id)`. |
| `sticker_banners` | `sticker` | `id`, `site_id`, `user_id`, `repository_id`, `date_begin_at`, `date_end_at`, `title`, `text`, `url`, `width`, `height`, `hide` (`false`), `size`, `publish` (`false`), `position`, `target_id`, `target_type`, `new_tab` (`false`), `click_count` (`0`), `shareable` (`false`) | FKs para `sites`, `users`, `repositories`. |
| `sticker_banner_sites` | `sticker` | `id`, `sticker_banner_id`, `site_id`, `position` | Compartilhamento de banners entre sites. |
| `feedback_groups` | `feedback` | `id`, `site_id`, `name`, `emails` (`text`), `position` | FK `sites`. Grupos de destinatários do Fale Conosco. |
| `feedback_messages` | `feedback` | `id`, `site_id`, `name`, `email`, `subject`, `message` (`text`), `read_status` (`false`) | FK `sites`. Mensagens recebidas. |
| `feedback_messages_groups` | `feedback` | `message_id`, `group_id` (sem PK) | FKs para `feedback_messages` e `feedback_groups`. |
| `acadufg_settings` | `acadufg` | `id`, `site_id`, `programa_id` | FK `sites`. Configuração da engine desativada `acadufg`. |

---

## 6. Observações de Integridade de Schema

- 🟢 **Tabelas sem Foreign Keys em nível de banco:** `pages`, `page_i18ns`, `albums`, `album_i18ns`, `album_photos`, `album_tags_albums`, `auth_sources`, `skins`, `components`, `journal_news_sites`, `journal_newsletters`, `journal_newsletter_histories`, `calendar_event_sites`, `sticker_banner_sites`. A integridade referencial depende exclusivamente dos callbacks `dependent:` do ActiveRecord.
- 🟢 **Tipo anômalo:** `album_photos.image_updated_at` é `string` (em `repositories.archive_updated_at` é `datetime`).
- 🟢 **Colunas `view_count` anuláveis:** `pages.view_count`, `albums.view_count` e `album_photos.view_count` não possuem `default: 0` no schema, exigindo `COALESCE(view_count, 0)` no `ViewsSyncService` (já tratado em `lib/weby/views_sync_service.rb:84`).
