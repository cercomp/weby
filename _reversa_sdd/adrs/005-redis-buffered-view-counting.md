# ADR-005: Contagem de Visualizações em Buffer Redis com Sincronização Periódica via Sidekiq

- **Status:** Aceito (Retroativo) — 🟢 CONFIRMADO
- **Data estimada:** 2026-12-04 (`98d8188e7`)
- **Contexto:** Escrever `UPDATE ... SET view_count = view_count + 1` no PostgreSQL a cada pageview ou navegação de foto no Lightbox gera contenção de lock em linhas quentes (`sites`, `pages`, `albums`, `album_photos`, `journal_news`, `calendar_events`). Por outro lado, exibir apenas o valor persistido no banco atrasava o feedback visual de views por foto no Lightbox.
- **Decisão:** Centralizar a contagem em `Weby::ViewsSyncService` + `SyncViewsJob`:
  - Incrementar hashes Redis (`weby:views:*`) em pipeline (`ApplicationController#count_view`) e via endpoint dedicado `POST /a/:album_id/album_photos/:id/register_view` (filtrando bots).
  - Somar `view_count` do PostgreSQL com `pending_counts` do Redis na renderização e no retorno JSON.
  - Agendar `SyncViewsJob` no máximo a cada 5 minutos (`SET weby:views:sync_scheduled 1 NX EX 300`), decrementando atomicamente no Redis antes de atualizar PostgreSQL com `COALESCE(view_count, 0) + val`, e mantendo fallback síncrono em banco caso Redis falhe.
- **Impacto:** Reduz drástica e seguramente a escrita no PostgreSQL sem perder acurácia em tempo real na interface.
