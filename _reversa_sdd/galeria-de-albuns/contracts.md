# Galeria de Álbuns, Contratos Externos (`contracts.md`)

> Artefato opcional (`doc_level: completo`) para endpoints JSON/HTTP e fila Sidekiq expostos por `galeria-de-albuns`. 🟢

## 1. Contrato HTTP — Download Assíncrono de ZIP

### `POST /a/:slug/prepare_download`
- **Headers requeridos:** `User-Agent` de navegador válido (bots/crawlers recebem `403`).
- **Respostas:**
  - `200 OK` (em processamento): `{"status": "processing"}`
  - `200 OK` (já em cache): `{"status": "ready", "download_url": "https://...presigned..."}`
  - `422 Unprocessable Entity` (álbum sem fotos): `{"status": "empty", "error": "album_empty"}`
  - `403 Forbidden` (bot/crawler) | `404 Not Found` (álbum inexistente ou privado)

### `GET /a/:slug/download_status`
- **Respostas:**
  - `200 OK`: `{"status": "idle" | "processing" | "ready" | "failed", "download_url"?: string, "error"?: string}`
  - `403 Forbidden` (bot/crawler) | `404 Not Found`

## 2. Contrato HTTP — Visualizações de Foto

### `POST /a/:album_id/album_photos/:id/register_view`
- **Headers requeridos:** `User-Agent` não-bot, CSRF token válido.
- **Respostas:**
  - `200 OK`: `{"views": 42}` (valor total = `album_photos.view_count` + pendente Redis `weby:views:album_photos`)
  - `403 Forbidden` (bot ou `User-Agent` vazio) | `404 Not Found`

## 3. Contrato de Fila — Sidekiq (`GenerateAlbumZipJob` e `SyncViewsJob`)

| Job | Fila | Peso | Argumentos | Política de Retry |
|-----|------|------|-----------|-------------------|
| `GenerateAlbumZipJob` | `zip_downloads` | `2` | `(album_id: Integer, expected_version: String \| nil)` | `retry_on StandardError, wait: :polynomially_longer, attempts: 3` |
| `SyncViewsJob` | `default` | `1` | `()` | Padrão Sidekiq; agendado por lock `weby:views:sync_scheduled` (TTL 300s) |
