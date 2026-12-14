# Notícias e Newsletters, Tarefas de Implementação

## Pré-requisitos
- [ ] Tabelas `journal_news`, `journal_news_i18ns`, `journal_news_sites`, `journal_newsletters`, `journal_newsletter_histories`

## Tarefas
- [ ] T-01, Sanitizar `sort_column`/`sort_direction` em `Journal::News.get_news_db`
  - Origem no legado: `vendor/engines/journal/app/models/journal/news.rb:203-219`
  - Critério de pronto: Whitelist de colunas de ordenação aplicada antes do `.order(...)`
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar agendamento (`published` vs `scheduled`), compartilhamento multi-site e confirmação de newsletter

## Ordem Sugerida
1. T-01 → TT-01

## Lacunas Pendentes (🔴)
Nenhuma lacuna aberta.
