# Adendo 006: Calendário Público de Eventos por Período, Intervalo de Dias e Botão Google Calendar

- **Data:** 2026-12-14
- **Contexto afetado:** `extensoes-e-engines/eventos-banners-e-feedback` (`RF-01`)
- **Tipo:** Evolução de especificação (sem alterar specs originais)
- **Commits:** `6dedd5eec`, `4add36ec3`, `3da7f3375`

## Motivação

A tela pública de listagem de eventos (`GET /events`) carregava um Web Component Polymer legado (`ufg-eventos`) hospedado externamente (`cercomp.github.io`) e o endpoint `GET /calendar` executava `get_events(fetch_all: true)` ignorando intervalo de datas, trazendo todo o histórico de eventos do site em uma única requisição.

## Comportamento Estabelecido

1. **Consulta estritamente limitada ao período (`GET /calendar`):**
   - Recebe `start` e `end` (ISO `YYYY-MM-DD`); na ausência ou erro de parsing, usa o mês corrente.
   - Aplica filtro SQL de sobreposição temporal (`calendar_events.begin_at <= :range_end AND COALESCE(calendar_events.end_at, calendar_events.begin_at) >= :range_start`), preservando eventos próprios e compartilhados via `calendar_event_sites`.
   - Impõe limites de segurança contra excesso de RAM/DB: `MAX_CALENDAR_RANGE_DAYS = 93` e `MAX_CALENDAR_EVENTS = 500`.
   - Suporta filtros opcionais `search`, `kind` (`regional`, `national`, `international`) e `tags` (categorias do evento ou `event_sites`).
   - Ordenação de `get_events` sanitizada via `Weby::SortSanitizer` (`Calendar::Event::ALLOWED_SORT_COLUMNS`).
   - `GET /events` em formato HTML não dispara consulta completa ao banco e repassa parâmetros iniciais (`month`, `day`, `start`, `end`, `search`, `kind`, `tags`, `view`).

2. **Seleção de intervalo de dias:**
   - Permite selecionar qualquer intervalo de datas (até 93 dias, inclusive cruzando meses) de duas formas: clicando em **Intervalo** (ou `Shift + clique`) para marcar início e fim diretamente na grade, ou pelos campos nativos **De** / **Até**.
   - Destaca o intervalo visualmente na grade (`.is-in-range`, `.is-range-start`, `.is-range-end`), exibe apenas os eventos sobrepostos ao intervalo na agenda/lista e sincroniza `?start=YYYY-MM-DD&end=YYYY-MM-DD` na URL.

3. **Botão Adicionar ao Google Calendar e Compartilhar:**
   - Gerado por `Calendar::GoogleCalendarUrl.build(event, event_url:)` no formato `https://calendar.google.com/calendar/render?action=TEMPLATE&...` com datas UTC (`YYYYMMDDTHHMMSSZ`), fallback de duração de 1 hora quando `end_at` é ausente/inválido, descrição sanitizada de HTML e local do evento.
   - Exposto nos cards da agenda em `/events` (junto com o botão **Compartilhar** estilo YouTube) e na página de detalhes do evento (`/e/:id`).

4. **Interface nativa responsiva e acessível:**
   - Remove completamente a dependência de `webcomponentsjs` e `cercomp.github.io/ufg-eventos`.
   - Desktop: grade mensal + painel de agenda do dia/intervalo/mês, seletor rápido de mês/ano, alternância Calendário/Lista, busca, filtros e cache em memória por período.
   - Mobile (`<= 640px` e `<= 359px`): `font-size: 16px` normalizado frente ao `body` dos temas, `overflow-x: clip`, `overflow-wrap: anywhere`, controles em grade responsiva, campos `De`/`Até` sem estouro lateral e ações dos cards em grade simétrica (1 + 2 botões).
   - Compatível com `--main-color`, `--bg` e folhas de alto contraste (`ufg2_contrast`, `level2_contrast`, `level3_contrast`, `alternative_contrast`).

## Arquivos Principais

- `vendor/engines/calendar/lib/calendar/google_calendar_url.rb`
- `vendor/engines/calendar/app/controllers/calendar/events_controller.rb`
- `vendor/engines/calendar/app/models/calendar/event.rb`
- `vendor/engines/calendar/app/views/calendar/events/index.html.erb`
- `vendor/engines/calendar/app/views/calendar/events/show.html.erb`
- `vendor/engines/calendar/app/assets/stylesheets/calendar/events_calendar.scss`
- `vendor/engines/calendar/app/assets/javascripts/calendar/events_calendar.js`
- `spec/lib/weby/calendar_events_period_and_ui_spec.rb`
