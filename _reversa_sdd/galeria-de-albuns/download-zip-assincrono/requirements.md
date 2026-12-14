# Download ZIP Assíncrono (`galeria-de-albuns/download-zip-assincrono`)

> Caso de uso aninhado em `galeria-de-albuns/`.

## Visão Geral
Gera pacotes `.zip` de álbuns em background via Sidekiq (`GenerateAlbumZipJob`), deduplicando requisições com lock distribuído Redis, armazenando cache versionado no S3 (ou `tmp/album_zips`) e entregando o arquivo diretamente via S3 Presigned URL sem bloquear o Puma. 🟢

## Responsabilidades
- Calcular versão determinística do álbum (`album.updated_at_photo_count_max_photo_updated_at`). 🟢
- Deduplicar enfileiramento com lock Redis (`SET NX EX 600`) e expor status via polling. 🟢
- Fazer streaming chunk-a-chunk das fotos originais do S3 para arquivo temporário e subir o ZIP ao bucket. 🟢

## Regras de Negócio
- Bots, crawlers e `User-Agent` vazio são bloqueados com 403 (`albums_controller.rb:201-206`). 🟢
- Álbuns vazios retornam 422 `{status: 'empty', error: 'album_empty'}` (`albums_controller.rb:100`). 🟢
- Presigned URL S3 tem TTL de 5 minutos e `Content-Disposition: attachment` sanitizado (`album_zip_service.rb:11,54-66`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Iniciar preparação assíncrona sem duplicar jobs simultâneos | Must | Duas chamadas paralelas geram apenas 1 job Sidekiq |
| RF-02 | Expor polling de status e entregar URL pré-assinada S3 ao concluir | Must | `download_status` evolui `processing` → `ready` com `download_url` válida por 5 min |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Performance | Streaming chunk-a-chunk S3 evitando carregar fotos inteiras em RAM | `lib/weby/album_zip_service.rb:217-221` | 🟢 |
| Disponibilidade | Retry polinomial (3x) no job + limpeza de lock garantida em `ensure` | `app/jobs/generate_album_zip_job.rb:3`, `album_zip_service.rb:133-138` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um álbum com fotos ainda sem ZIP em cache
Quando dois usuários chamam POST /a/:slug/prepare_download simultaneamente
Então apenas a primeira chamada adquire o lock Redis e enfileira GenerateAlbumZipJob
E ambas recebem {status: "processing"}

Dado que uma nova foto é adicionada ao álbum após um ZIP pronto
Quando um usuário solicita download novamente
Então a string version muda automaticamente e um novo ZIP é gerado sem servir o cache obsoleto
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Orquestração assíncrona Sidekiq + Redis + S3 Presigned | Must | Crítico para estabilidade de memória/threads em produção |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `lib/weby/album_zip_service.rb` | `Weby::AlbumZipService` | 🟢 |
| `app/jobs/generate_album_zip_job.rb` | `GenerateAlbumZipJob` | 🟢 |
| `app/controllers/sites/albums_controller.rb` | `prepare_download`, `download_status`, `generate` | 🟢 |
