# Galeria de Álbuns, Tarefas de Implementação

## Pré-requisitos
- [ ] Tabelas `albums`, `album_i18ns`, `album_photos`, `album_tags`, `album_tags_albums`
- [ ] Redis + Sidekiq worker ativo na fila `zip_downloads`
- [ ] Variáveis `STORAGE_*_ALBUM` (ou `STORAGE_*`) configuradas para S3

## Tarefas
- [ ] T-01, Aplicar whitelist em `sort_column` no `Sites::AlbumsController#get_albums` e alinhar visibilidade de superadmin em `ensure_album_visible!`
  - Origem no legado: `app/controllers/sites/albums_controller.rb:115-127,197-199`
  - Critério de pronto: `sort` só aceita colunas seguras; superadmin visualiza álbum privado consistentemente em ambos controllers
  - Confiança: 🟢

- [ ] T-02, Avaliar substituição de `URI.open` em `AlbumPhotosController#download` por Presigned URL S3 (reduzindo memória no Puma)
  - Origem no legado: `app/controllers/sites/album_photos_controller.rb:45-53`
  - Critério de pronto: Download de foto original em S3 não buffering imagem inteira na RAM do worker web
  - Confiança: 🟡

- [ ] T-03, Implementar rotina ou confirmar lifecycle S3 para limpeza de caches antigos `up/*/albums/*/cache/album_*.zip`
  - Origem no legado: `lib/weby/album_zip_service.rb:38-40,223-233`
  - Critério de pronto: Versões antigas de ZIP são expiradas automaticamente (via lifecycle S3 ou cleanup no worker)
  - Confiança: 🔴

## Tarefas de Teste
- [ ] TT-01, Testar `AlbumZipService` (cache hit, lock NX concorrente, falha/TTL 5m, Presigned URL, fallback local)
- [ ] TT-02, Testar `Sites::AlbumPhotosController#register_view` (incremento Redis, retorno JSON, bloqueio 403 para bots)
- [ ] TT-03, Testar bloqueio de filename duplicado em `AlbumPhoto` e transação `make_cover!`

## Ordem Sugerida
1. T-01 → TT-01..TT-03 → T-02 → T-03 (após Q-04)

## Lacunas Pendentes (🔴)
- Q-04: Confirmar se existe lifecycle rule no Ceph/S3 para objetos `*/cache/album_*.zip`
