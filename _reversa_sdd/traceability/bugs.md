<!-- GENERATED, DO NOT EDIT: regenerado por /reversa-debugger-graph em 2026-12-16T14:22:30-03:00 a partir de 11 bugs (1 restrito omitido) -->

# Espelho de Rastreabilidade de Bugs (`_reversa_sdd/traceability/bugs.md`)

> Projecao derivada dos `bug.md` em `_reversa_bugs/`. As specs originais permanecem somente leitura; deltas de comportamento vivem em `_reversa_sdd/addenda/`. Registros com `visibility: restricted` sao omitidos deste espelho.

## `_reversa_sdd/cms-paginas-e-menus/gestao-de-paginas-e-busca/design.md#fluxo-principal`

- `BUG-20261208-K4M9` (`resolved`/`fixed`, `P1`): Erro 500 na busca /search por passagem posicional de Hash ao Searchkick no Ruby 3.3 e ausencia de fallback SQL (`_reversa_bugs/busca-elasticsearch/bugs/BUG-20261208-K4M9-erro-500-busca-elasticsearch/`, adendo `_reversa_sdd/addenda/bug-BUG-20261208-K4M9-v001.md`)

## `_reversa_sdd/extensoes-e-engines/noticias-e-newsletters/design.md#interface`

- `BUG-20261208-K4M9` (`resolved`/`fixed`, `P1`): Erro 500 na busca /search por passagem posicional de Hash ao Searchkick no Ruby 3.3 e ausencia de fallback SQL (`_reversa_bugs/busca-elasticsearch/bugs/BUG-20261208-K4M9-erro-500-busca-elasticsearch/`, adendo `_reversa_sdd/addenda/bug-BUG-20261208-K4M9-v001.md`)
- `BUG-20261214-FHR7` (`resolved`/`fixed`, `P1`): Rota GET /feed sem teto de per_page, sem cache HTTP/Rails e com N+1 na serializacao RSS/Atom (`_reversa_bugs/infra-assets-e-pipeline/bugs/BUG-20261214-FHR7-feed-sem-teto-per-page-cache-e-n-plus-1/`, adendo `_reversa_sdd/addenda/bug-BUG-20261214-FHR7-v001.md`)

## `_reversa_sdd/extensoes-e-engines/noticias-e-newsletters/requirements.md#regras-de-negocio`

- `BUG-20261210-SLFH` (`resolved`/`fixed`, `P1`): `Journal::News` nao reindexa `Journal::NewsSite` no Elasticsearch ao publicar, editar ou atualizar noticias (`_reversa_bugs/busca-elasticsearch/bugs/BUG-20261210-SLFH-noticias-nao-reindexam-elastic-ao-publicar-ou-editar/`, adendo `_reversa_sdd/addenda/bug-BUG-20261210-SLFH-v001.md`)

## `_reversa_sdd/extensoes-e-engines/noticias-e-newsletters/requirements.md#requisitos-nao-funcionais`

- `BUG-20261214-FHR7` (`resolved`/`fixed`, `P1`): Rota GET /feed sem teto de per_page, sem cache HTTP/Rails e com N+1 na serializacao RSS/Atom (`_reversa_bugs/infra-assets-e-pipeline/bugs/BUG-20261214-FHR7-feed-sem-teto-per-page-cache-e-n-plus-1/`, adendo `_reversa_sdd/addenda/bug-BUG-20261214-FHR7-v001.md`)

## `_reversa_sdd/extensoes-e-engines/noticias-e-newsletters/design.md#fluxo-principal`

- `BUG-20261210-SLFH` (`resolved`/`fixed`, `P1`): `Journal::News` nao reindexa `Journal::NewsSite` no Elasticsearch ao publicar, editar ou atualizar noticias (`_reversa_bugs/busca-elasticsearch/bugs/BUG-20261210-SLFH-noticias-nao-reindexam-elastic-ao-publicar-ou-editar/`, adendo `_reversa_sdd/addenda/bug-BUG-20261210-SLFH-v001.md`)
- `BUG-20261214-FHR7` (`resolved`/`fixed`, `P1`): Rota GET /feed sem teto de per_page, sem cache HTTP/Rails e com N+1 na serializacao RSS/Atom (`_reversa_bugs/infra-assets-e-pipeline/bugs/BUG-20261214-FHR7-feed-sem-teto-per-page-cache-e-n-plus-1/`, adendo `_reversa_sdd/addenda/bug-BUG-20261214-FHR7-v001.md`)

## `_reversa_sdd/architecture.md#1-visao-arquitetural-geral`

- `BUG-20261208-K4M9` (`resolved`/`fixed`, `P1`): Erro 500 na busca /search por passagem posicional de Hash ao Searchkick no Ruby 3.3 e ausencia de fallback SQL (`_reversa_bugs/busca-elasticsearch/bugs/BUG-20261208-K4M9-erro-500-busca-elasticsearch/`, adendo `_reversa_sdd/addenda/bug-BUG-20261208-K4M9-v001.md`)

## `_reversa_sdd/galeria-de-albuns/requirements.md#requisitos-nao-funcionais`

- `BUG-20261210-A8M4` (`resolved`/`fixed`, `P2`): Quebra de layout mobile na listagem de albuns (/albums) no campo de pesquisa e na paginacao (`_reversa_bugs/galeria-de-albuns/bugs/BUG-20261210-A8M4-responsividade-mobile-listagem-albuns/`, adendo `_reversa_sdd/addenda/bug-BUG-20261210-A8M4-v001.md`)

## `_reversa_sdd/galeria-de-albuns/design.md`

- `BUG-20261210-A8M4` (`resolved`/`fixed`, `P2`): Quebra de layout mobile na listagem de albuns (/albums) no campo de pesquisa e na paginacao (`_reversa_bugs/galeria-de-albuns/bugs/BUG-20261210-A8M4-responsividade-mobile-listagem-albuns/`, adendo `_reversa_sdd/addenda/bug-BUG-20261210-A8M4-v001.md`)

## `_reversa_sdd/galeria-de-albuns/visualizacoes-e-lightbox/requirements.md#regras-de-negocio`

- `BUG-20261210-R63W` (`resolved`/`fixed`, `P1`): `Sites::AlbumPhotosController#show` executa carga completa antes de falhar com 404 lento ou 500 em requisicoes nao-XHR/nao-JS (`_reversa_bugs/galeria-de-albuns/bugs/BUG-20261210-R63W-album-photos-show-formato-nao-js-404-lento-e-500/`, adendo `_reversa_sdd/addenda/bug-BUG-20261210-R63W-v001.md`)

## `_reversa_sdd/galeria-de-albuns/visualizacoes-e-lightbox/design.md#fluxo-principal`

- `BUG-20261210-R63W` (`resolved`/`fixed`, `P1`): `Sites::AlbumPhotosController#show` executa carga completa antes de falhar com 404 lento ou 500 em requisicoes nao-XHR/nao-JS (`_reversa_bugs/galeria-de-albuns/bugs/BUG-20261210-R63W-album-photos-show-formato-nao-js-404-lento-e-500/`, adendo `_reversa_sdd/addenda/bug-BUG-20261210-R63W-v001.md`)

## `_reversa_sdd/galeria-de-albuns/contracts.md`

- `BUG-20261210-R63W` (`resolved`/`fixed`, `P1`): `Sites::AlbumPhotosController#show` executa carga completa antes de falhar com 404 lento ou 500 em requisicoes nao-XHR/nao-JS (`_reversa_bugs/galeria-de-albuns/bugs/BUG-20261210-R63W-album-photos-show-formato-nao-js-404-lento-e-500/`, adendo `_reversa_sdd/addenda/bug-BUG-20261210-R63W-v001.md`)

## `_reversa_sdd/galeria-de-albuns/download-zip-assincrono/requirements.md#regras-de-negocio`

- `BUG-20261214-7HU4` (`resolved`/`fixed`, `P1`): Downloads de albuns (fallback sincrono em #generate) e fotos S3 (#download em memoria sem bloqueio a bots) esgotam RAM e timeout no worker Puma (`_reversa_bugs/infra-assets-e-pipeline/bugs/BUG-20261214-7HU4-downloads-albuns-fotos-s3-em-memoria-worker-puma/`, adendo `_reversa_sdd/addenda/bug-BUG-20261214-7HU4-v001.md`)

## `_reversa_sdd/galeria-de-albuns/download-zip-assincrono/requirements.md#requisitos-nao-funcionais`

- `BUG-20261214-7HU4` (`resolved`/`fixed`, `P1`): Downloads de albuns (fallback sincrono em #generate) e fotos S3 (#download em memoria sem bloqueio a bots) esgotam RAM e timeout no worker Puma (`_reversa_bugs/infra-assets-e-pipeline/bugs/BUG-20261214-7HU4-downloads-albuns-fotos-s3-em-memoria-worker-puma/`, adendo `_reversa_sdd/addenda/bug-BUG-20261214-7HU4-v001.md`)

## `_reversa_sdd/adrs/003-async-album-zip-sidekiq-s3-presigned.md`

- `BUG-20261214-7HU4` (`resolved`/`fixed`, `P1`): Downloads de albuns (fallback sincrono em #generate) e fotos S3 (#download em memoria sem bloqueio a bots) esgotam RAM e timeout no worker Puma (`_reversa_bugs/infra-assets-e-pipeline/bugs/BUG-20261214-7HU4-downloads-albuns-fotos-s3-em-memoria-worker-puma/`, adendo `_reversa_sdd/addenda/bug-BUG-20261214-7HU4-v001.md`)

## `_reversa_sdd/nucleo-multissite/resolucao-de-tenant/design.md`

- `BUG-20261210-T4D8` (`resolved`/`fixed`, `P1`): Login falha silenciosamente em sites de dominio externo sob Public Suffix (ex. `perm.go.gov.br`) por calculo incorreto de `tld_length` no Rails 8 (`_reversa_bugs/nucleo-multissite/bugs/BUG-20261210-T4D8-sessao-cookie-dominio-externo-rails8/`, adendo `_reversa_sdd/addenda/bug-BUG-20261210-T4D8-v001.md`)

## `_reversa_sdd/nucleo-multissite/requirements.md#requisitos-funcionais`

- `BUG-20261214-UBKA` (`resolved`/`fixed`, `P2`): Paleta de cores em Configurar Tema exibe apenas radio buttons vazios por remocao dos estilos .color-pick-container e .color-pick-option (`_reversa_bugs/nucleo-multissite/bugs/BUG-20261214-UBKA-paleta-cores-configurar-tema-sem-estilo/`, `spec-correta`)

## `_reversa_sdd/adrs/001-upgrade-rails8-ruby33-compat-shims.md`

- `BUG-20261210-T4D8` (`resolved`/`fixed`, `P1`): Login falha silenciosamente em sites de dominio externo sob Public Suffix (ex. `perm.go.gov.br`) por calculo incorreto de `tld_length` no Rails 8 (`_reversa_bugs/nucleo-multissite/bugs/BUG-20261210-T4D8-sessao-cookie-dominio-externo-rails8/`, adendo `_reversa_sdd/addenda/bug-BUG-20261210-T4D8-v001.md`)

## `_reversa_sdd/infra-assets-e-pipeline/requirements.md#requisitos-nao-funcionais`

- `BUG-20261214-IJNV` (`resolved`/`fixed`, `P0`): Containers Docker sem limite de memoria (CONSTRAINT_NONE) e Puma 8 sem reciclagem de workers por RSS permitem OOM global na VM (`_reversa_bugs/infra-assets-e-pipeline/bugs/BUG-20261214-IJNV-docker-sem-limite-memoria-e-puma-sem-reciclagem-rss/`, adendo `_reversa_sdd/addenda/bug-BUG-20261214-IJNV-v001.md`)

## `_reversa_sdd/infra-assets-e-pipeline/design.md#fluxo-principal`

- `BUG-20261214-IJNV` (`resolved`/`fixed`, `P0`): Containers Docker sem limite de memoria (CONSTRAINT_NONE) e Puma 8 sem reciclagem de workers por RSS permitem OOM global na VM (`_reversa_bugs/infra-assets-e-pipeline/bugs/BUG-20261214-IJNV-docker-sem-limite-memoria-e-puma-sem-reciclagem-rss/`, adendo `_reversa_sdd/addenda/bug-BUG-20261214-IJNV-v001.md`)

## `_reversa_sdd/extensoes-e-engines/eventos-banners-e-feedback/requirements.md#requisitos-funcionais`

- `BUG-20261216-YWUQ` (`resolved`/`fixed`, `P2`): Erro Refused to get unsafe header Location em html-imports.js ao abrir /events (`_reversa_bugs/eventos/bugs/BUG-20261216-YWUQ-events-html-imports-unsafe-location-header/`, `spec-correta`)

## `_reversa_sdd/extensoes-e-engines/eventos-banners-e-feedback/design.md#interface`

- `BUG-20261216-YWUQ` (`resolved`/`fixed`, `P2`): Erro Refused to get unsafe header Location em html-imports.js ao abrir /events (`_reversa_bugs/eventos/bugs/BUG-20261216-YWUQ-events-html-imports-unsafe-location-header/`, `spec-correta`)
