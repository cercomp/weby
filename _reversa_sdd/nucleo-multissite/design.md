# Núcleo Multi-Site, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| GET | `/` (GlobalDomain) | `page`, `search`, `grouping` | Catálogo HTML de sites visíveis | 200 |
| GET | `/` (Subdomain) | host do site | Home do portal na skin ativa | 200, 404 |
| GET / PATCH | `/admin/edit` (Subdomain) | `site` params | Edição do portal | 200, 302, 403 |
| GET | `/admin/backups`, `/admin/generate` | flags (`pages`, `news`, `files`, `type`) | ZIP binário | 200, 403 |
| POST | `/admin/import` | `upload` (XML/JSON) | Redirect com flash | 302, 403 |
| POST | `/count/:model/:id` | `model`, `id` | Incrementa `click_count` | 200 |

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `Weby::Subdomain.matches?` | `(request)` | `Boolean` | Constraint de rotas; armazena domínio resolvido em `request.env` e `Weby::Current` (thread-safe) |
| `Weby::ViewsSyncService.sync_all!` | `()` | `Hash<String, Integer>` | Flush atômico de 6 hashes Redis → PostgreSQL |
| `ActivityRecord.extract_changes` | `(loggeable)` | `Hash<String, Array>` | Inspeciona `saved_changes`, `i18ns` e associações join |

## Fluxo Principal
1. `config/routes.rb` avalia `Weby::Subdomain.matches?(request)` antes de `Weby::GlobalDomain`. 🟢
2. `ApplicationController` executa cadeia de `before_action`: `redirect_to_ssl` → `set_tld_length` → `set_global_vars` (carrega `@site`, `@current_rights`, `@global_menus` cache 30 min e `@global_components` recursivo) → `set_contrast` → `set_locale` → `set_view_types` → `maintenance_mode`. 🟢
3. Ao finalizar a action, `after_action :weby_clear` limpa `Weby::Cache.request` e `Weby::Settings`; `after_action :count_view` enfileira incrementos em pipeline Redis e agenda `SyncViewsJob` com lock `NX EX 300`. 🟢
4. Erros em produção são interceptados por `rescue_from` → `render_404` / `render_500` (grava em `log/error.log` com `@error_code` e reporta ao Rollbar). 🟢

## Fluxos Alternativos
- **Redis indisponível:** `count_view` captura `StandardError` e executa `increment_views_in_db` diretamente no PostgreSQL. 🟢
- **Preview de skin (`params[:preview_skin]`):** `choose_layout` e `set_global_vars` carregam a skin especificada sem ativá-la permanentemente. 🟢
- **Token CSRF inválido:** `handle_invalid_authenticity_token` redireciona com mensagem amigável (HTML) ou retorna `422` (JS/JSON). 🟢

## Dependências
- `auth_rbac` — `current_user`, `current_roles_assigned`, `test_permission`. 🟢
- `cms_pages_menus` — `Menu`, `Component`, `Repository`. 🟢
- `infra_assets_pipeline` — Redis (`Weby.redis`), Sidekiq (`SyncViewsJob`), S3 (`BackupsController`). 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Multi-tenancy Shared DB/Schema filtrado por `site_id` + `acts_as_multisite` | `lib/weby/multisites.rb:8-18` | 🟢 |
| Variáveis de skin armazenadas em JSON canônico e lidas sem `eval()` via `Weby::SafeHashSerializer` | `app/models/skin.rb:64-109`, `lib/weby/safe_hash_serializer.rb` | 🟢 |
| Diff de auditoria em coluna PostgreSQL `jsonb` | `db/schema.rb:59`, `app/models/activity_record.rb:92-153` | 🟢 |
| Buffer de views em Redis com decremento negativo pré-UPDATE SQL | `lib/weby/views_sync_service.rb:74-93` | 🟢 |

## Estado Interno
- `Weby::Cache.request` (hash isolado por requisição via `Weby::Current`, limpo em `after_action :weby_clear`). 🟢
- `Weby::Subdomain` armazena resolução em `request.env['weby.site_domain']` / `Weby::Current` (thread-safe sob Puma multi-thread; substituiu `@site_domain`). 🟢
- `Weby::ImportContext` isola mapeamento de IDs por importação de backup (thread-safe; substituiu `Import::Application::CONVAR` global). 🟢

## Observabilidade
- `log/error.log` (vinculado a `/dev/stderr` no Docker) com formato `<error_code>:<timestamp>|<site>|<exception>|<msg>|<backtrace>|<url>|<params>`. 🟢
- `Rollbar.error` em produção (`application_controller.rb:197`). 🟢
- `Rails.logger.warn` em falhas Redis (`ViewsSyncService`, `count_view`) e CSRF. 🟢

## Riscos e Lacunas
- 🟢 DT-02 resolvida (`001`): `ApplicationController#count_click` restrito à whitelist estática `CLICKABLE_MODELS` (`'banner' => Sticker::Banner`) + ID numérico, retornando `400 Bad Request` para entradas inválidas.
- 🟢 DT-01 resolvida (`001`): `Skin#variables`, `Component#settings` e `Role#permissions` migrados para `Weby::SafeHashSerializer` sem `eval()`.
- 🟢 DT-05 resolvida (`001`): estado mutável de classe (`@site_domain`, `@ritems`, `CONVAR`) substituído por `request.env`, `Weby::Current` e `Weby::ImportContext`.
- 🔴 Confirmar desativação definitiva da tabela `views` (Q-02).
