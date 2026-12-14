# Gestão de Páginas e Busca, Tarefas de Implementação

## Pré-requisitos
- [ ] Tabelas `pages`, `page_i18ns`, `posts_repositories`

## Tarefas
- [ ] T-01, Sanitizar `sort_column` e `sort_direction` com whitelist explícita em `Page.get_pages_db`
  - Origem no legado: `app/models/page.rb:131-138`
  - Critério de pronto: Input arbitrário em `sort_column` não chega ao SQL `ORDER BY`
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar `with_search` modos 0, 1 e 2 + `should_be_own_files` + `recover`/`empty_bin`

## Ordem Sugerida
1. T-01 → TT-01

## Lacunas Pendentes (🔴)
Nenhuma lacuna aberta.
