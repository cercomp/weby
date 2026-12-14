# Galeria de Álbuns (`galeria-de-albuns`)

> Módulo de topo correspondente a `albums_gallery` (`granularity: hybrid`).

## Visão Geral
Extensão embutida no core (`gallery`) para gestão e exibição pública de álbuns fotográficos institucionais com layout Masonry estilo Unsplash, capa hero centralizada, Lightbox contínuo com contagem de visualizações por foto via Redis e geração assíncrona de downloads ZIP via Sidekiq + S3 Presigned URLs. 🟢

## Responsabilidades
- Gerenciar álbuns multilíngues (`Album` + `album_i18ns`), fotos ordenadas (`AlbumPhoto`) e tipos de álbum (`AlbumTag`). 🟢
- Armazenar fotos em 3 variantes (`o` original, `t` 200x200#, `f` 600x450) em bucket S3 dedicado (`STORAGE_*_ALBUM`) ou disco local. 🟢
- Exibir álbuns públicos com hero de capa, paginação em múltiplos de 3 (30/página) e manifesto JSON contínuo para Lightbox. 🟢
- Contabilizar visualizações por foto em tempo real via `POST register_view` + Redis (`ViewsSyncService`) sem duplicar contagem. 🟢
- Gerar arquivos ZIP de álbuns assincronamente via Sidekiq (`GenerateAlbumZipJob`), com lock Redis, cache versionado em S3 e entrega via Presigned URL (TTL 5 min). 🟢

## Regras de Negócio
- Todo álbum exige foto de capa (`cover_photo`), slug válido (`^[a-z0-9-]*[a-z]+[a-z0-9-]*$`) e respeita `photos_limit` da extensão `gallery` (`app/models/album.rb:6,20-22,81-89`). 🟢
- `AlbumPhoto` rejeita nomes de arquivo duplicados dentro do mesmo álbum (`check_duplicate_filename` + `throw :abort`) e impõe limite de 1 MB quando `limit_photo_size == 1` (`app/models/album_photo.rb:58,108-134`). 🟢
- `make_cover!` garante atomicamente apenas uma capa (`is_cover = true`) por álbum (`album_photo.rb:80-85`). 🟢
- Álbuns não publicados retornam 404 para visitantes; só o autor (e superadmin em `AlbumPhotosController`) pode visualizar (`albums_controller.rb:197-199`, `album_photos_controller.rb:78`). 🟢
- Endpoints de ZIP (`generate`, `prepare_download`, `download_status`) e `register_view` bloqueiam bots/crawlers com `403 Forbidden` (`albums_controller.rb:79,99,107,201-206`, `album_photos_controller.rb:37-39`). 🟢
- Política de expiração/lifecycle de ZIPs antigos em `up/<site>/albums/<album>/cache/` no S3 precisa ser confirmada (`questions.md` Q-04). 🔴

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | CRUD administrativo de álbuns, fotos (com capa única e bloqueio de duplicidade) e tipos (`AlbumTag`) | Must | Upload duplicado retorna erro; definir capa desmarca a anterior |
| RF-02 | Exibir álbum público com capa hero centralizada, grid Masonry (30/página múltiplo de 3) e Lightbox contínuo | Must | Navegação no Lightbox percorre todas as fotos do álbum sem parar na página 1 |
| RF-03 | Registrar visualizações por foto via `POST register_view` somando BD + Redis pendente | Must | Abrir/navegar foto no Lightbox retorna `{views: N}` atualizado e sincroniza via `SyncViewsJob` |
| RF-04 | Preparar e entregar download ZIP assíncrono via Sidekiq + Redis lock + S3 Presigned URL | Must | `prepare_download` enfileira job; `download_status` retorna `ready` + `download_url` sem travar Puma |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Performance | Streaming chunk-a-chunk do S3 no worker e fallback streaming de 64 KB | `lib/weby/album_zip_service.rb:217-221`, `albums_controller.rb:172` | 🟢 |
| Escalabilidade | Lock Redis (`NX EX 600`) deduplicando builds concorrentes + fila Sidekiq `zip_downloads` (peso 2) | `lib/weby/album_zip_service.rb:10,93`, `config/sidekiq.yml:3` | 🟢 |
| Disponibilidade | Retry polinomial (3 tentativas) em `GenerateAlbumZipJob` + fallback streaming síncrono em `generate` | `app/jobs/generate_album_zip_job.rb:3`, `albums_controller.rb:95` | 🟢 |
| Segurança | Proteção anti-bot/crawler em ZIP e `register_view`; URL pré-assinada S3 expira em 5 min | `lib/weby/album_zip_service.rb:11`, `albums_controller.rb:201-206` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um álbum publicado com 10 fotos no S3
Quando um visitante clica em baixar álbum (POST /a/:slug/prepare_download)
Então o sistema adquire lock Redis, enfileira GenerateAlbumZipJob e retorna status "processing"
E após o worker concluir, GET /a/:slug/download_status retorna status "ready" e download_url pré-assinada

Dado um crawler (User-Agent "Googlebot" ou "curl")
Quando solicita POST /a/:slug/prepare_download ou POST /a/:slug/album_photos/:id/register_view
Então o servidor responde HTTP 403 Forbidden
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| CRUD de Álbuns/Fotos e Galeria Masonry/Lightbox | Must | Funcionalidade central da extensão `gallery` |
| Download ZIP assíncrono + proteção anti-bot | Must | Evita indisponibilidade de workers Puma sob carga |
| Contagem de visualizações por foto via Redis | Must | Evita contenção de banco em navegação intensiva |

## Casos de Uso Aninhados
- [download-zip-assincrono/](./download-zip-assincrono/requirements.md) — Orquestração Sidekiq/Redis/S3 Presigned URL
- [visualizacoes-e-lightbox/](./visualizacoes-e-lightbox/requirements.md) — Registro de views por foto e manifesto Lightbox

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/models/album.rb`, `album_photo.rb`, `album_tag.rb` | Models da galeria | 🟢 |
| `app/controllers/sites/albums_controller.rb` | `Sites::AlbumsController` | 🟢 |
| `app/controllers/sites/album_photos_controller.rb` | `Sites::AlbumPhotosController` | 🟢 |
| `lib/weby/album_zip_service.rb` | `Weby::AlbumZipService` | 🟢 |
| `app/jobs/generate_album_zip_job.rb`, `sync_views_job.rb` | Jobs Sidekiq | 🟢 |
