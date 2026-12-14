# Fluxograma — Módulo `albums_gallery`

> Gerado pelo **Arqueólogo** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

## Galeria Masonry/Lightbox, Visualizações por Foto e Download ZIP Assíncrono

```mermaid
flowchart TD
    Open["Visitante abre /a/:slug"] --> Load["Carrega fotos ordenadas (30/página múltiplo de 3) + manifesto JSON + pending_counts Redis"]
    Load --> UI["Renderiza Hero da capa centralizado + Grid Masonry"]

    UI --> ClickPhoto["Usuário abre foto no Lightbox"]
    ClickPhoto --> PostView["POST /a/:slug/album_photos/:id/register_view"]
    PostView --> BotV{"Bot ou UA vazio?"}
    BotV -->|Sim| V403["403 Forbidden"]
    BotV -->|Não| IncV["ViewsSyncService.increment_photo_view! (Redis + agenda SyncViewsJob)"]
    IncV --> UpdUI["Retorna JSON {views: total} e atualiza contador na UI"]

    UI --> ClickZip["Usuário clica em Baixar Álbum (.zip)"]
    ClickZip --> Prep["POST /a/:slug/prepare_download"]
    Prep --> BotZ{"Bot/Crawler ou álbum vazio?"}
    BotZ -->|Bot| Z403["403 Forbidden"]
    BotZ -->|Vazio| Z422["422 Unprocessable Entity"]
    BotZ -->|Válido| Cached{"ZIP versão atual já existe no S3/local?"}
    Cached -->|Sim| ReadyUrl["Retorna status=ready + S3 Presigned URL (TTL 5 min)"]
    Cached -->|Não| Lock{"Redis SET NX lock (TTL 10 min)"}
    Lock -->|Já em curso| Poll["Retorna status=processing -> cliente faz polling em /download_status"]
    Lock -->|Adquirido| EnqJob["Enfileira GenerateAlbumZipJob (fila zip_downloads)"]
    EnqJob --> Worker["Sidekiq Worker: stream fotos S3 -> tmp ZIP -> upload S3 cache -> status=ready"]
    Worker --> Poll
    Poll --> ReadyUrl
```
