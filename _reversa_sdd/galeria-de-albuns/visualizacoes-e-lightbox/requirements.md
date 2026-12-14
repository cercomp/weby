# Visualizações por Foto e Lightbox (`galeria-de-albuns/visualizacoes-e-lightbox`)

> Caso de uso aninhado em `galeria-de-albuns/`.

## Visão Geral
Entrega o manifesto completo das fotos do álbum para o Lightbox Masonry (navegação contínua, gestos touch/teclado e capa hero centralizada) e registra cada visualização individual de foto via endpoint assíncrono `register_view` integrado ao `ViewsSyncService`. 🟢

## Responsabilidades
- Expor no HTML/JSON o manifesto `@all_photos_json` com `fullUrl`, `previewUrl`, `thumbUrl`, `downloadUrl`, `viewUrl` e `views` (BD + Redis pendente). 🟢
- Incrementar visualizações por foto via `POST /a/:album_id/album_photos/:id/register_view` sem duplicar via `after_action :count_view`. 🟢
- Sincronizar contadores acumulados do Redis para `album_photos.view_count` no PostgreSQL a cada 5 minutos. 🟢

## Regras de Negócio
- `register_view` ignora `after_action :count_view` (`skip_after_action :count_view, only: [:register_view]`) e bloqueia bots/UA vazio com `403` (`album_photos_controller.rb:8,36-43`). 🟢
- `count_view` trata requisições XHR de `album_photos` incrementando apenas `weby:views:album_photos` (`photo_only_xhr`), sem inflar o contador do site/álbum (`application_controller.rb:215-226`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Renderizar capa hero centralizada + grid Masonry + manifesto completo para Lightbox | Must | Clicar em qualquer foto abre Lightbox com navegação por todas as fotos do álbum |
| RF-02 | Contabilizar e devolver total atualizado de visualizações ao abrir/navegar cada foto | Must | `POST register_view` retorna `{views: N}` refletindo `BD + Redis` imediatamente |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Performance | Lookup em lote `HMGET` de todas as fotos do álbum em 1 round-trip Redis | `lib/weby/views_sync_service.rb:17-29`, `albums_controller.rb:46` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado uma foto com view_count=10 no PostgreSQL e 2 views pendentes no Redis
Quando o visitante abre a foto no Lightbox e o cliente chama POST register_view
Então o endpoint incrementa Redis para 3, agenda SyncViewsJob e retorna HTTP 200 com {"views": 13}

Dado que o cliente não envia User-Agent
Quando chama POST register_view
Então o endpoint responde HTTP 403 Forbidden sem alterar o contador
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Manifesto Lightbox + `register_view` via Redis | Must | Experiência principal da galeria pública |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/controllers/sites/albums_controller.rb` | `show` (`@all_photos_json`, `@pending_photo_views`) | 🟢 |
| `app/controllers/sites/album_photos_controller.rb` | `show`, `register_view` | 🟢 |
| `lib/weby/views_sync_service.rb` | `pending_counts`, `increment_photo_view!`, `sync_all!` | 🟢 |
