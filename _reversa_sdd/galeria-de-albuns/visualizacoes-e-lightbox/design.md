# Visualizações por Foto e Lightbox, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| POST | `/a/:album_id/album_photos/:id/register_view` | `album_id`, `id` | `{"views": Integer}` | 200, 403, 404 |

## Fluxo Principal
1. `AlbumsController#show` e `AlbumPhotosController#show` chamam `ViewsSyncService.pending_counts('weby:views:album_photos', ids)` em 1 `HMGET`. 🟢
2. Front-end envia `POST` para `photo.viewUrl` (com CSRF token) quando a foto é aberta ou trocada no Lightbox. 🟢
3. `register_view` chama `ViewsSyncService.increment_photo_view!(@album_photo)`: `HINCRBY`, `schedule_periodic_sync!` e retorno `view_count.to_i + pending`. 🟢

## Fluxos Alternativos
- **Redis indisponível:** `increment_photo_view!` cai para `AlbumPhoto.increment_counter(:view_count, album_photo.id)` e retorna `reload.view_count.to_i`. 🟢

## Dependências
- `Weby::ViewsSyncService`, `SyncViewsJob`, `Weby::Bots`, Redis. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| `COALESCE(view_count, 0) + val` no SQL porque `album_photos.view_count` é anulável no schema | `lib/weby/views_sync_service.rb:84`, `db/schema.rb:89` | 🟢 |

## Estado Interno
- Hash Redis `weby:views:album_photos` (`photo_id => delta`) + lock `weby:views:sync_scheduled`. 🟢

## Observabilidade
- `Rails.logger.warn` em erros Redis com fallback automático. 🟢

## Riscos e Lacunas
- Nenhuma lacuna aberta para este caso de uso. 🟢
