# ADR-006: Auditoria Estruturada com Diffs em JSONB no `ActivityRecord`

- **Status:** Aceito (Retroativo) — 🟢 CONFIRMADO
- **Data estimada:** 2026-11-21 a 2026-11-25 (`088605c90`, `88248bac1`)
- **Contexto:** O histórico de atividades registrava apenas a ação executada e `params.inspect` em texto livre, dificultando auditar exatamente quais campos de páginas, notícias, eventos ou arquivos haviam sido alterados por cada gestor.
- **Decisão:** Adicionar coluna `differences` (`jsonb`, default `{}`) em `activity_records` e implementar `ActivityRecord.extract_changes(loggeable)`, que captura automaticamente pares `[valor_anterior, valor_novo]` do model principal, das traduções `i18ns` (com sufixo de locale quando multilíngue) e das associações multi-site (`news_sites`, `event_sites`, `banner_sites`), filtrando `IGNORED_ATTRIBUTES` (senhas, tokens e `view_count`) e formatando datas, booleanos e nomes de `Repository`.
- **Impacto:** Garante rastreabilidade editorial legível e pesquisável no painel administrativo sem vazar credenciais no log de auditoria.
