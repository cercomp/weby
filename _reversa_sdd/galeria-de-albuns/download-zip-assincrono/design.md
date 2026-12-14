# Download ZIP Assíncrono, Design Técnico

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `AlbumZipService#version` | `()` | `String` | `"#{album.updated_at.to_i}_#{count}_#{max_ts}"` |
| `AlbumZipService#enqueue_if_needed!` | `()` | `{status:, enqueued:}` | Checa cache → lock NX → enfileira job |
| `AlbumZipService#build_zip_for!` | `(expected_version = nil)` | `Boolean` | Gera em `Dir.mktmpdir`, persiste em `cache/albums/...`, limpa obsoletos (`cleanup_stale_caches!`), agenda purga expirada (`schedule_expired_cleanup!`) e libera lock em `ensure` |
| `AlbumZipService#presigned_download_url` | `()` | `String \| nil` | TTL 300s, `attachment` |
| `AlbumZipService.purge_expired_caches!` | `(ttl_days:, dry_run:)` | `Hash` | Varre `CACHE_PREFIX_ROOT` e prefixo legado / `tmp/album_zips/` removendo ZIPs acima do TTL |

## Fluxo Principal
1. `enqueue_if_needed!` verifica `cached_ready?` (existência + idade dentro de `ALBUM_ZIP_CACHE_TTL_DAYS`, padrão 1 dia) e aciona `schedule_expired_cleanup!`. 🟢
2. Se não existe (ou expirou), executa `redis.set(lock_key, '1', nx: true, ex: 600)`, grava status `processing` (TTL 24h) e enfileira `GenerateAlbumZipJob` na fila `zip_downloads`. 🟢
3. Worker executa `build_zip_for!`: abre `Dir.mktmpdir`, streama objetos S3 em `Zip::ZipFile`, faz `upload_file` para `cache/albums/<site_id>/<album_id>/album_<version>.zip`, remove versões obsoletas via `cleanup_stale_caches!(keep_version: active_version)`, agenda varredura periódica via `schedule_expired_cleanup!`, grava status `ready` e apaga lock em `ensure`. 🟢
4. Edições/exclusões em `Album` e `AlbumPhoto` disparam `CleanupAlbumZipCacheJob` via `after_commit` (atraso `PRESIGNED_URL_TTL` em edições; imediato em exclusão); varreduras periódicas de expiração por idade rodam via `PurgeExpiredAlbumZipCachesJob` (trava Redis `weby:album_zip:expired_sweep_scheduled` e hook de boot em `config/initializers/sidekiq.rb`). 🟢

## Fluxos Alternativos
- **Falha no worker:** grava status `failed` com `error: e.class.name` (TTL 5 min), libera lock e re-lança exceção para retry Sidekiq. 🟢
- **Versão mudou durante fila:** `ensure` libera ambos locks (`active_version` e `expected_version`). 🟢

## Dependências
- `aws-sdk-s3`, `zip-zip`, `redis`, `sidekiq`, `GenerateAlbumZipJob`, `CleanupAlbumZipCacheJob`, `PurgeExpiredAlbumZipCachesJob`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Cache de status em Redis separado do lock para manter `ready`/`failed` visível após fim do lock | `lib/weby/album_zip_service.rb:9-10,235-241` | 🟢 |

## Estado Interno
- Chaves Redis `weby:album_zip:*`, `weby:album_zip_lock:*` e `weby:album_zip:expired_sweep_scheduled` (`SET NX EX`); objeto S3 sob prefixo dedicado `cache/albums/<site_id>/<album_id>/album_<version>.zip` (`CACHE_PREFIX_ROOT = 'cache/albums/'`), mantendo purga retrocompatível do prefixo legado `up/<site_id>/albums/<album_id>/cache/`; cache local em `tmp/album_zips/`. 🟢

## Observabilidade
- `Rails.logger.warn` em falhas Redis/enqueue e erros transitórios de limpeza S3/local (nunca aborta o build principal). 🟢

## Riscos e Lacunas
- 🟢 Lacuna Q-04 encerrada (features `002` e `003`): limpeza de versões obsoletas por edição/exclusão e expiração automática por idade (TTL padrão 1 dia via `ALBUM_ZIP_CACHE_TTL_DAYS`) administradas integralmente pela aplicação + rake tasks `weby:albums:cleanup_stale_zips` e `weby:albums:purge_expired_zips`.
