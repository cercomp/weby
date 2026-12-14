# Adendo: Expiração Automática por Idade do Cache ZIP de Álbuns (TTL 1 Dia)

> Feature: `003-expiracao-cache-zip-albuns`
> Data: `2026-12-07`
> Cenário: `legado`

## Vigência

Vigente desde 2026-12-07.
Superado pela re-extração de 2026-12-08.

## Resumo da entrega

Esta entrega adiciona gerenciamento automático de expiração por idade (TTL padrão de **1 dia**, configurável via `ALBUM_ZIP_CACHE_TTL_DAYS`) para caches ZIP de álbuns no S3/MinIO/Ceph e no disco local (`tmp/album_zips/`), administrado integralmente pelo Weby via Sidekiq e trava distribuída no Redis (`weby:album_zip:expired_sweep_scheduled`), sem exigir Lifecycle Policy manual nem permissão administrativa de bucket. Novos caches S3 passaram a usar o prefixo dedicado `cache/albums/<site_id>/<album_id>/` (mantendo purga retrocompatível do prefixo legado `up/<site_id>/albums/<album_id>/cache/`). Foram concluídas **8 de 8 ações** (`T001`–`T008`) com 0 falhas e **23 specs RSpec verdes**.

## Impacto por artefato da extração

| Artefato | Seção | Tipo de impacto | Delta |
|----------|-------|-----------------|-------|
| `_reversa_sdd/galeria-de-albuns/download-zip-assincrono/design.md` | `#estado-interno` | `regra-alterada` | Novos caches ZIP no S3/MinIO/Ceph passaram a ser gravados sob `cache/albums/<site_id>/<album_id>/album_<version>.zip` (`CACHE_PREFIX_ROOT`), mantendo limpeza retrocompatível do prefixo legado `up/<site_id>/albums/<album_id>/cache/` e adicionando a chave Redis `weby:album_zip:expired_sweep_scheduled`. |
| `_reversa_sdd/galeria-de-albuns/download-zip-assincrono/design.md` | `#fluxo-principal` | `regra-alterada` | `Weby::AlbumZipService#cached_ready?` passou a validar a idade do cache contra `ALBUM_ZIP_CACHE_TTL_DAYS` (padrão 1 dia), e `enqueue_if_needed!` / `build_zip_for!` acionam `schedule_expired_cleanup!` para agendar varreduras periódicas de expiração. |
| `_reversa_sdd/architecture.md` | `#1-visao-arquitetural-geral` | `componente-novo` | Adicionados `PurgeExpiredAlbumZipCachesJob` (fila `zip_downloads`), hook `Sidekiq.configure_server` `config.on(:startup)` em `config/initializers/sidekiq.rb` e rake task `weby:albums:purge_expired_zips` (`DRY_RUN=1` padrão), além da atualização de `weby:albums:cleanup_stale_zips` para prefixo novo + legado + TTL. |
| `_reversa_sdd/inventory.md` | `#6-cobertura-de-testes` | `regra-nova` | Adicionado `spec/jobs/purge_expired_album_zip_caches_job_spec.rb` e expandido `spec/lib/weby/album_zip_service_spec.rb` (23 examples, 0 failures na suíte de álbuns/ZIP). |

## Regras sob vigilância

Watch items criados em `_reversa_forward/003-expiracao-cache-zip-albuns/regression-watch.md`:

- `W001`, `W002`

## Fontes

- `_reversa_forward/003-expiracao-cache-zip-albuns/requirements.md`
- `_reversa_forward/003-expiracao-cache-zip-albuns/roadmap.md`
- `_reversa_forward/003-expiracao-cache-zip-albuns/actions.md`
- `_reversa_forward/003-expiracao-cache-zip-albuns/progress.jsonl`
- `_reversa_forward/003-expiracao-cache-zip-albuns/legacy-impact.md`
- `_reversa_forward/003-expiracao-cache-zip-albuns/regression-watch.md`
