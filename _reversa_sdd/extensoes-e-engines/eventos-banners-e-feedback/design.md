# Eventos, Banners e Fale Conosco, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| GET | `/events`, `/e/:slug`, `/calendar` | `start`, `end`, `tags`, `fetch_all` | HTML / FullCalendar JSON | 200, 404 |
| POST / DELETE | `/admin/events/:id/share`, `/unshare` | `target_site` | Vínculo `calendar_event_sites` | 200, 302, 403 |
| GET | `/banners` | filtros de categoria/site | JSON `sticker_banners` | 200, 404 |
| GET / POST | `/feedback`, `/messages` | `feedback_message`, `captcha` | HTML + envio SMTP | 200, 302 |

## Fluxo Principal
1. `Calendar::Event.as_fullcalendar_json` formata eventos para o componente FullCalendar (`id`, `title`, `start`, `end`, `url`, `color`, `description`). 🟢
2. `Sticker::Banner` suporta destino polimórfico (`target`) ou URL livre e incrementa `click_count` via `POST /count/banner/:id`. 🟢
3. `Feedback::MessagesController#create` valida SimpleCaptcha, salva mensagem associada aos grupos escolhidos e dispara e-mail. 🟢

## Fluxos Alternativos
- **Elasticsearch com `fetch_all` em `Calendar::Event`:** força `per_page = 10000` para popular visão mensal completa (`event.rb:211-214`). 🟢

## Dependências
- `fullcalendar-rails`, `simple_captcha2`, `rails-observers`, `searchkick`, `ActionMailer`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| `calendar_events.parent_event_id` com `ON DELETE CASCADE` para propagação de remoção | `db/schema.rb:666` | 🟢 |

## Estado Interno
- `calendar_events.deleted_at`, `sticker_banners.publish`/`hide`/`click_count`, `feedback_messages.read_status`. 🟢

## Observabilidade
- `record_activity` + `count_view` (`weby:views:events`). 🟢

## Riscos e Lacunas
- 🟢 `Calendar::Event#sync_fields` chama `YAML.load(value)` (`event.rb:78`) — trocar por `YAML.safe_load`.
- 🟢 `Calendar::Event#same_date?` definido duas vezes (`event.rb:89-103`).
- 🟢 `.order(params[:sort_column] + ' ' + params[:sort_direction])` em `Calendar::Event.get_events_db:232`.
