# ADR-003: Download Assíncrono de ZIP de Álbuns via Sidekiq, Redis Lock e S3 Presigned URL

- **Status:** Aceito (Retroativo) — 🟢 CONFIRMADO
- **Data estimada:** 2026-12-04 (`3a421b916`, `566dc9e29`)
- **Contexto:** A geração síncrona de arquivos ZIP de álbuns com dezenas ou centenas de fotos em alta resolução travava workers Puma, consumia memória excessiva em requisições HTTP longas e ficava vulnerável a abusos por crawlers/bots.
- **Decisão:** Introduzir `Weby::AlbumZipService` e `GenerateAlbumZipJob` (fila prioritária `zip_downloads` no Sidekiq):
  1. Bloquear bots/crawlers nos endpoints de download (`403 Forbidden`).
  2. Versionar o cache pela tupla `(album.updated_at, photos.count, max(photo.updated_at))`.
  3. Usar lock distribuído Redis (`SET NX EX 600`) para deduplicar gerações simultâneas.
  4. Fazer streaming chunk-a-chunk do S3 para arquivo temporário, subir o ZIP resultante para `up/<site>/albums/<album>/cache/album_<version>.zip` e entregar ao cliente via **S3 Presigned URL** (TTL 5 min) após polling em `/download_status`.
- **Impacto:** Desacopla completamente o download pesado dos workers Puma e escala para álbuns grandes, introduzindo dependência operacional de Redis + Sidekiq worker (com fallback local/streaming quando S3 não está configurado).
