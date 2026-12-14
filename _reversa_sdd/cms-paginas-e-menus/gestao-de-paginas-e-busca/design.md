# Gestão de Páginas e Busca, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| GET | `/p/:id` | `id` (slug ou id numérico) | Página HTML | 200, 404 |
| GET | `/pages`, `/search` | `search`, `search_type` (0/1/2), `page`, `per_page`, `sort` | Lista paginada | 200 |
| PUT | `/admin/pages/:id/toggle`, `/recover` | `id` | Atualiza `publish` ou limpa `deleted_at` | 200, 302, 403 |

## Fluxo Principal
1. `find_page` (`application_controller.rb:521-527`) testa `^\d+\-?` para buscar por ID ou por `slug`. 🟢
2. `Page.get_pages` checa `ENV['ELASTICSEARCH_URL'].present?` e delega para `Page.perform_search` (Searchkick via `Weby::ElasticQueryHelper` com `**kwargs` Ruby 3.3 e `normalize_pagination` com padrão `DEFAULT_PER_PAGE = 25`), envolvido em `Weby::ElasticQueryHelper.with_db_fallback`: se o Elasticsearch falhar ou estiver indisponível, degrada automaticamente para `get_pages_db` (`site.pages.published.with_search` com ordenação validada via `Weby::SortSanitizer`). 🟢
3. A partial `app/views/sites/pages/_list.html.erb` usa safe navigation (`@site&.`) para tolerar consultas sem contexto completo. 🟢

## Fluxos Alternativos
- **Modo `search_type`:** `0` busca substring inteira; `1` separa por espaço exigindo `AND`; `2` exige `OR` em `title`, `text` e `users.first_name`. 🟢

## Dependências
- `Trashable`, `HasSlug`, `PageElastic`, `Weby::ContentI18n`, `Kaminari`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Inclusão condicional de `PageElastic` no carregamento da classe baseada em ENV | `app/models/page.rb:4-6` | 🟢 |

## Estado Interno
- `publish` (boolean) e `deleted_at` (timestamp). 🟢

## Observabilidade
- `record_activity` + `count_view` (`weby:views:pages`). 🟢

## Riscos e Lacunas
- 🟢 Remediado (`001` e `BUG-20261208-K4M9`): ordenação SQL validada via `Weby::SortSanitizer` (`ALLOWED_SORT_COLUMNS`), busca Searchkick compatibilizada com Ruby 3.3 `**kwargs` e fallback automático para SQL ativo em erros de transporte/query.
