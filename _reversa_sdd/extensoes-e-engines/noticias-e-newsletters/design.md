# Notícias e Newsletters, Design Técnico

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `Journal::News.get_news` | `(site, params)` | `Relation \| Searchkick::Results` | Roteia entre `get_news_es` (via `Weby::ElasticQueryHelper.with_db_fallback`, `**kwargs` Ruby 3.3 e `normalize_pagination`) e `get_news_db` (ordenação via `Weby::SortSanitizer`) |
| `Journal::News#published?` / `scheduled?` | `()` | `Boolean` | Verifica `status` e `date_begin_at` |

## Fluxo Principal
1. Criação via `new_or_clone` já instancia `own_news_site` (`journal_news_sites` para `site_id`). 🟢
2. `NewsPositionObserver` mantém coerência da coluna `position` em notícias de capa. 🟢
3. Busca pública filtra `available.published`, tags (`acts-as-taggable-on` via `normalize_tags`) e texto (`with_search` ou Searchkick com fallback automático para SQL em falhas do Elasticsearch). A partial `_list.html.erb` usa safe navigation (`@extension&.`, `user`) para tolerar portais sem extensão `journal` ativa. 🟢

## Fluxos Alternativos
- **URL externa (`news.url`):** `Journal::News#link` redireciona para URL externa quando preenchida em vez de `news_url(self)`. 🟢

## Dependências
- `Trashable`, `OwnRepository`, `HasSlug`, `Weby::ContentI18n`, `rails-observers`, `searchkick`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Separação entre conteúdo (`journal_news`) e exibição por portal (`journal_news_sites`) | `vendor/engines/journal/app/models/journal/news.rb:18-22` | 🟢 |

## Estado Interno
- `status` (`draft`/`review`/`published`), `deleted_at`, `date_begin_at`, `date_end_at`. 🟢

## Observabilidade
- `record_activity` (capturando diffs de `news`, `i18ns` e `news_sites`) + `count_view` (`weby:views:news`). 🟢

## Riscos e Lacunas
- 🟢 Remediado (`001` e `BUG-20261208-K4M9`): ordenação SQL validada via `Weby::SortSanitizer`, kwargs Searchkick corrigidos no Ruby 3.3 e degradação automática para SQL em falhas do Elasticsearch.
