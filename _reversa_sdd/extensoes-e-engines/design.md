# Extensões e Rails Engines, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| CRUD | `/admin/news`, `/news`, `/n/:slug` (`journal`) | `journal_news`, `news_sites`, `tags` | HTML / JSON / RSS | 200, 302, 403, 404 |
| CRUD | `/admin/events`, `/events`, `/e/:slug`, `/calendar` (`calendar`) | `calendar_event`, `start`, `end` | HTML / FullCalendar JSON | 200, 302, 403, 404 |
| CRUD | `/admin/banners`, `/banners` (`sticker`) | `sticker_banner` | HTML / JSON | 200, 302, 403, 404 |
| CRUD / POST | `/admin/messages`, `/admin/groups`, `/feedback`, `/messages` (`feedback`) | `feedback_message`, `captcha` | HTML / E-mail | 200, 302, 403 |

## Fluxo Principal
1. `Gemfile:112-114` carrega todas as gems em `vendor/engines/*`; `config/initializers/weby.rb:33-41` carrega cada `init.rb` registrando instâncias em `Weby.extensions`. 🟢
2. `config/routes.rb:181-188` avalia `constraints(extension)` e injeta o bloco retornado por `<Engine>::Routes.load`. 🟢
3. Cada engine fornece seu próprio `lib/weby/config/rights.yml` (mesclado por `Weby::Rights`) e componentes em `lib/weby/components/*` (carregados em `view_paths` e `assets.paths`). 🟢

## Fluxos Alternativos
- **Extensão embutida no core (`:from_core`):** `gallery` não monta rotas pelo loop de `Weby.extensions`, pois suas rotas já estão declaradas diretamente em `config/routes.rb:147-179`. 🟢

## Dependências
- Core (`Site`, `User`, `Repository`, `Trashable`, `HasSlug`, `Weby::ContentI18n`, `ActivityRecord`), `acts-as-taggable-on`, `searchkick`, `rails-observers`, `fullcalendar-rails`, `simple_captcha2`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Compartilhamento cross-site via tabela join com ordenação local (`position`/`front`) | `journal_news_sites`, `calendar_event_sites`, `sticker_banner_sites` | 🟢 |
| Registro de extensão lê `VERSION` via `eval(name.to_s.titleize)::VERSION` | `lib/weby/extension.rb:7` | 🟢 |

## Estado Interno
- `Weby.extensions` (hash em memória populado no boot). 🟢
- `extensions.settings` (JSONB por site/extensão). 🟢

## Observabilidade
- `record_activity` audita inclusive alterações em `news_sites`, `event_sites` e `banner_sites` (`activity_record.rb:133`). 🟢
- `count_view` contabiliza `weby:views:news` e `weby:views:events` via Redis. 🟢

## Riscos e Lacunas
- 🟢 Concatenação SQL em `.order(params[:sort_column] + ' ' + params[:sort_direction])` em `Journal::News.get_news_db:210,215` e `Calendar::Event.get_events_db:232` (DT-03).
- 🟢 `Calendar::Event#same_date?` duplicado (`event.rb:89-103`) e `Calendar::Event#sync_fields` usa `YAML.load` sem `safe_load` (`event.rb:78`).
- 🔴 `acadufg` comentado em `init.rb` (Q-01).
