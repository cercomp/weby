# Galeria de Álbuns, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| GET | `/albums`, `/a/:slug` | `page`, `album_tag`, `search` | HTML / JS / JSON (`@all_photos_json`) | 200, 404 |
| GET | `/a/:album_id/album_photos/:id` | `album_id`, `id` | HTML / JS / JSON | 200, 404 |
| GET | `/a/:album_id/album_photos/:id/download` | `album_id`, `id` | Imagem `attachment` | 200, 404 |
| POST | `/a/:album_id/album_photos/:id/register_view` | `album_id`, `id` | `{views: Integer}` | 200, 403, 404 |
| POST | `/a/:slug/prepare_download` | `slug` | `{status, download_url?, error?}` | 200, 403, 422, 404 |
| GET | `/a/:slug/download_status` | `slug` | `{status, download_url?, error?}` | 200, 403, 404 |
| GET | `/a/:slug/generate` | `slug` | Redirect S3 Presigned ou stream ZIP | 200, 302, 403, 404 |

## Fluxo Principal
1. `Sites::AlbumsController#show` carrega todas as fotos ordenadas por `position`, pagina em blocos de 30 (arredondado para múltiplo de 3 exceto na última página), busca `pending_counts` no Redis e gera `@all_photos_json`. 🟢
2. Ao abrir/navegar no Lightbox, o front-end envia `POST register_view`, incrementando `weby:views:album_photos` via `ViewsSyncService.increment_photo_view!` e atualizando o contador na tela. 🟢
3. Ao acionar download ZIP, `prepare_download` chama `Weby::AlbumZipService#enqueue_if_needed!`; se não houver cache para `version`, adquire lock Redis, enfileira `GenerateAlbumZipJob` e o cliente faz polling em `download_status` até receber `download_url` (Presigned S3 TTL 5 min). 🟢

## Fluxos Alternativos
- **Sem S3 configurado:** `AlbumZipService` salva em `tmp/album_zips/<site>_<album>_<version>.zip` e `generate` serve via `send_file`. 🟢
- **Acesso direto a `/a/:slug/generate` sem cache pronto:** executa `stream_generated_zip` em `Dir.mktmpdir` com chunks de 64 KB e remove o diretório no `ensure`. 🟢

## Dependências
- `paperclip`, `aws-sdk-s3`, `zip-zip` (`rubyzip`), `sidekiq`, `redis`, `Weby::ViewsSyncService`, `Weby::Bots`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Bucket S3 exclusivo para álbuns (`STORAGE_*_ALBUM`) com fallback para `STORAGE_*` | `app/models/album_photo.rb:22-48`, `lib/weby/album_zip_service.rb:171-185` | 🟢 |
| Chave de cache ZIP versionada por `(album.updated_at, photo_count, max_photo_updated_at)` | `lib/weby/album_zip_service.rb:26-40` | 🟢 |
| `skip_after_action :count_view, only: [:register_view]` evitando dupla contagem | `app/controllers/sites/album_photos_controller.rb:8` | 🟢 |

## Estado Interno
- Redis `weby:album_zip:<site>:<album>:<ver>` (JSON status, TTL 24h; falha 5m). 🟢
- Redis `weby:album_zip_lock:<site>:<album>:<ver>` (TTL 10m). 🟢
- Redis `weby:views:album_photos` e `weby:views:albums`. 🟢

## Observabilidade
- `Rails.logger.warn` em falhas de leitura/escrita Redis ou enqueue do job (`album_zip_service.rb:106,248,254,261`). 🟢

## Riscos e Lacunas
- 🔴 Sem limpeza automática de objetos antigos `cache/album_*.zip` no S3 quando o álbum é editado (Q-04).
- 🟢 `Sites::AlbumsController#get_albums:125` concatena `sort_column + ' ' + sort_direction` sem whitelist (DT-03).
- 🟡 `Sites::AlbumsController#ensure_album_visible!` não libera superadmin em álbum privado (ao contrário de `AlbumPhotosController#find_visible_album_photo`).
- 🟡 `AlbumPhotosController#download:51` carrega a imagem S3 inteira em memória via `URI.open(image.url(:o)).read` em vez de redirecionar para Presigned URL.
