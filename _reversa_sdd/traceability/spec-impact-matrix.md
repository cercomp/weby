# Spec Impact Matrix — Weby

> Gerado pelo **Arquiteto** (Reversa v1.3.6) em `2026-12-05`
> Mapeia quais módulos/specs impactam quais outros módulos em caso de alteração ou refatoração.

---

## Matriz de Dependência e Impacto Direto

Leitura: linha **Modificado** impacta colunas marcadas com **Alto**, **Médio** ou **Baixo**.

| Módulo Modificado ↓ \ Impactado → | `multisite_core` | `auth_rbac` | `cms_pages_menus` | `albums_gallery` | `api_v1` | `extensions_engines` | `infra_assets_pipeline` |
|-----------------------------------|------------------|-------------|-------------------|------------------|----------|----------------------|-------------------------|
| **`multisite_core`** | — | **Alto** (tenant/roles/session) | **Alto** (Site/Skin/Cache/Views) | **Alto** (Site/ViewsSync/Activity) | **Alto** (Site CRUD/Skin/Seed) | **Alto** (Site/Multisites/Views/Activity) | **Médio** (Redis/Cache) |
| **`auth_rbac`** | **Alto** (`current_user`, `test_permission`, `maintenance_mode`) | — | **Médio** (`check_authorization`, autoria) | **Médio** (`ensure_album_visible!`, admin gallery) | **Alto** (`User` lookup, `local_admin` role) | **Médio** (`rights.yml` mesclado) | **Baixo** (env LDAP/CAFe) |
| **`cms_pages_menus`** | **Médio** (`top_banner_id`, `@global_menus`, `@global_components`) | **Baixo** (`User` restrict_with_error) | — | **Médio** (`HasSlug`, `ContentI18n`, `albums_list` comp) | **Alto** (endpoints `pages`, `menus`, `menu_items`, `components`) | **Alto** (`Repository`, `Trashable`, `ContentI18n`, `PostsRepository`, `Component`) | **Médio** (Paperclip S3, ES) |
| **`albums_gallery`** | **Baixo** (`Site#albums`, `ViewsSyncService` hash) | **Baixo** (`rights.yml` albums) | **Baixo** (componente `albums_list`) | — | **Nenhum** | **Baixo** (extensão core `gallery`) | **Alto** (Sidekiq `zip_downloads`, `STORAGE_*_ALBUM`, Redis) |
| **`api_v1`** | **Médio** (cria/altera/destrói `Site`) | **Baixo** (atribui `local_admin`) | **Médio** (cria/edita `Page`, `MenuItem`, `Component`) | **Nenhum** | — | **Nenhum** | **Baixo** (`rswag` docs) |
| **`extensions_engines`** | **Médio** (`Site` associações, `BackupsController`) | **Médio** (`rights.yml` por engine) | **Médio** (componentes em `lib/weby/components`, `MenuItem` target) | **Nenhum** | **Nenhum** | — | **Baixo** (assets/migrations das engines) |
| **`infra_assets_pipeline`** | **Alto** (Redis, PostgreSQL, SSL, `ASSETS_LOCAL`) | **Médio** (Devise/Session cookies, Captcha fontes) | **Alto** (Paperclip S3, Sprockets, Searchkick ES) | **Alto** (Sidekiq worker, S3 Presigned, Redis) | **Baixo** (Puma/CORS/Rswag) | **Médio** (Paperclip/ES/assets das engines) | — |

---

## Caminhos Críticos de Propagação (Blast Radius)

1. **Alteração em `ApplicationController` (`multisite_core`):** afeta 100% dos controllers do core e das 5 engines (resolução de `@site`, RBAC, locale, `count_view`, `record_activity`, `render_404`/`500`).
2. **Alteração em `Role#permissions` / `Skin#variables` / `Component#settings` (remoção de `eval` — DT-01):** exige migração coordenada em `multisite_core`, `auth_rbac`, `cms_pages_menus`, `api_v1` e `BackupsController#import`.
3. **Alteração em `Weby::Assets` / `production.rb` / `.gitlab-ci.yml` (`infra_assets_pipeline`):** impacta simultaneamente assets estáticos, uploads Paperclip (`Repository`, `Banner`, `News`) e mídia/ZIPs de `albums_gallery`.
4. **Alteração em `Weby::ContentI18n` ou `Trashable` (`cms_pages_menus`):** impacta `Page`, `MenuItem`, `Album`, `Journal::News`, `Calendar::Event`, `Repository` e `ActivityRecord.extract_changes`.
