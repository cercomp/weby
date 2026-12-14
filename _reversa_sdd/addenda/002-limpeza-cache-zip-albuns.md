# Adendo: Limpeza Automática de Cache ZIP de Álbuns

> Feature: `002-limpeza-cache-zip-albuns`
> Data: `2026-12-05`
> Cenário: `legado`

## Vigência

Vigente desde 2026-12-05.
Superado pela re-extração de 2026-12-08.

## Resumo da entrega

Esta entrega encerra a lacuna **Q-04** (`_reversa_sdd/questions.md#pergunta-4`), transferindo para a própria aplicação a limpeza automática de caches ZIP obsoletos e órfãos de álbuns no Ceph/S3 e no disco local. Foram concluídas **8 de 8 ações** (`T001`–`T008`) com 0 falhas.

## Impacto por artefato da extração

| Artefato | Seção | Tipo de impacto | Delta |
|----------|-------|-----------------|-------|
| `_reversa_sdd/galeria-de-albuns/download-zip-assincrono/design.md` | `#fluxo-principal` | `regra-alterada` | `Weby::AlbumZipService#build_zip_for!` agora executa `cleanup_stale_caches!` após `persist_zip` para apagar versões anteriores do mesmo álbum no S3/Ceph ou disco local sem falhar o build em erro transitório. |
| `_reversa_sdd/galeria-de-albuns/download-zip-assincrono/design.md` | `#riscos-e-lacunas` | `regra-alterada` | A lacuna Q-04 foi resolvida: o ciclo de vida dos caches ZIP agora é gerenciado pela aplicação via `CleanupAlbumZipCacheJob` (fila `zip_downloads`), callbacks `after_commit` em `Album` e `AlbumPhoto` e rake task `weby:albums:cleanup_stale_zips`. |
| `_reversa_sdd/architecture.md` | `#1-visao-arquitetural-geral` | `componente-novo` | Adicionados o job assíncrono `CleanupAlbumZipCacheJob` na fila `zip_downloads` e a rake task opcional `weby:albums:cleanup_stale_zips` (`DRY_RUN=1` padrão). |
| `_reversa_sdd/inventory.md` | `#6-cobertura-de-testes` | `regra-nova` | Adicionados e expandidos 3 arquivos de specs RSpec cobrindo limpeza S3/local em `AlbumZipService`, `CleanupAlbumZipCacheJob` e callbacks em `Album`. |

## Regras sob vigilância

Watch items criados em `_reversa_forward/002-limpeza-cache-zip-albuns/regression-watch.md`:

- `W001`

## Fontes

- `_reversa_forward/002-limpeza-cache-zip-albuns/requirements.md`
- `_reversa_forward/002-limpeza-cache-zip-albuns/roadmap.md`
- `_reversa_forward/002-limpeza-cache-zip-albuns/actions.md`
- `_reversa_forward/002-limpeza-cache-zip-albuns/progress.jsonl`
- `_reversa_forward/002-limpeza-cache-zip-albuns/legacy-impact.md`
- `_reversa_forward/002-limpeza-cache-zip-albuns/regression-watch.md`
