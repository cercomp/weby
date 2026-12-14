# Relatório de Confiança — Weby

> Gerado pelo **Revisor** (Reversa v1.3.6) em `2026-12-08` (re-extração consolidada)
> Granularidade: `hybrid` (`19` units: `7` módulos + `12` casos de uso aninhados) | `doc_level: completo` | `answer_mode: file`

---

## Resumo Geral

| Nível | Quantidade | Percentual |
|-------|-----------|------------|
| 🟢 CONFIRMADO | 538 | 96% |
| 🟡 INFERIDO   | 13  | 2%  |
| 🔴 LACUNA     | 13  | 2%  |
| **Total**     | **564** | **100%** |

**Confiança geral:** **97%** `(538 + 13 × 0.5) / 564 × 100`

> Nota: Após a re-extração de `2026-12-08`, **GAP-04** (lifecycle de ZIPs de álbuns) e a parte de `eval()` de **GAP-05** (DT-01) foram encerradas com evidência 🟢 no código. Restam **4 perguntas pendentes** (Q-01, Q-02, Q-03 e parte Authlogic de Q-05) em [questions.md](./questions.md) e [gaps.md](./gaps.md).

---

## Por Spec (Unit)

| Unit (`_reversa_sdd/...`) | Arquivos | 🟢 | 🟡 | 🔴 | Confiança |
|---------------------------|----------|----|----|----|-----------|
| `nucleo-multissite/` | 3 | 55 | 1 | 2 | 96% |
| `nucleo-multissite/resolucao-de-tenant/` | 3 | 27 | 1 | 0 | 98% |
| `nucleo-multissite/backup-e-importacao/` | 3 | 27 | 1 | 1 | 95% |
| `autenticacao-e-rbac/` | 3 | 42 | 0 | 1 | 98% |
| `autenticacao-e-rbac/login-ldap-e-shibboleth/` | 3 | 27 | 1 | 0 | 98% |
| `autenticacao-e-rbac/controle-de-permissoes/` | 3 | 23 | 0 | 0 | 100% |
| `cms-paginas-e-menus/` | 3 | 38 | 1 | 0 | 99% |
| `cms-paginas-e-menus/gestao-de-paginas-e-busca/` | 3 | 21 | 0 | 0 | 100% |
| `cms-paginas-e-menus/menus-componentes-e-repositorio/` | 3 | 23 | 0 | 0 | 100% |
| `galeria-de-albuns/` | 4 | 39 | 3 | 0 | 96% |
| `galeria-de-albuns/download-zip-assincrono/` | 3 | 25 | 0 | 0 | 100% |
| `galeria-de-albuns/visualizacoes-e-lightbox/` | 3 | 20 | 0 | 0 | 100% |
| `api-rest-v1/` | 4 | 30 | 1 | 3 | 90% |
| `api-rest-v1/provisionamento-de-sites/` | 3 | 19 | 0 | 0 | 100% |
| `extensoes-e-engines/` | 3 | 32 | 0 | 4 | 89% |
| `extensoes-e-engines/noticias-e-newsletters/` | 3 | 23 | 0 | 0 | 100% |
| `extensoes-e-engines/eventos-banners-e-feedback/` | 3 | 23 | 0 | 0 | 100% |
| `infra-assets-e-pipeline/` | 4 | 30 | 3 | 0 | 95% |
| `infra-assets-e-pipeline/isolamento-de-assets-s3/` | 3 | 20 | 0 | 0 | 100% |

---

## Verificações de Integridade Realizadas

1. **Completude canônica (19/19 units):** Todas as 19 pastas de unit possuem `requirements.md`, `design.md` e `tasks.md` completos (`missing = []`), além de `contracts.md` nos 3 módulos com contratos externos (`galeria-de-albuns/`, `api-rest-v1/`, `infra-assets-e-pipeline/`).
2. **Consistência entre matrizes e units:** Corrigida contagem de units aninhadas em `traceability/code-spec-matrix.md` (`11` → `12`, total `19` units / `60` arquivos de unit). `traceability/spec-impact-matrix.md` validada contra as dependências reais de `modules.json`.
3. **Verificação de regressão semântica (`step-04` — 2026-12-08):** Verificadas **3 features** (`001`, `002`, `003`) e **9 watch items** (`W001`–`W006`, `W001`, `W001`–`W002`) — resultado: **9 🟢 verdes, 0 🟡 amarelos, 0 🔴 vermelhos**. Todos os **4 adendos** em `_reversa_sdd/addenda/` foram reconciliados e marcados como superados pela re-extração de `2026-12-08`.

---

## Lacunas Pendentes 🔴

### `extensoes-e-engines/`
- **Status oficial da engine `acadufg`** — registro comentado em `vendor/engines/acadufg/init.rb`
  - Pergunta correspondente: `questions.md#pergunta-1`

### `nucleo-multissite/`
- **Futuro da tabela `views` e estatísticas detalhadas** — `Stats are off for now` em `application_controller.rb:205`
  - Pergunta correspondente: `questions.md#pergunta-2`

### `api-rest-v1/`
- **Consumidores reais e obrigatoriedade de `apps.active == true`** — `authenticate_app` ignora `active`
  - Pergunta correspondente: `questions.md#pergunta-3`

### `galeria-de-albuns/` (Resolvida ✅)
- ~~**Lifecycle/expiração de caches antigos `*/cache/album_*.zip` no S3**~~ — Encerrada via features `002` e `003` (`CleanupAlbumZipCacheJob`, `PurgeExpiredAlbumZipCachesJob`, prefixo `cache/albums/` e TTL padrão 1 dia).

### `autenticacao-e-rbac/`
- **Contas Authlogic remanescentes** (parte `eval()` já resolvida em `001` via `Weby::SafeHashSerializer`) — depende do estado de dados em produção
  - Pergunta correspondente: `questions.md#pergunta-5`

---

## Recomendações Prioritárias

- [x] **Segurança (Prioridade Máxima — Concluído em `001`):** DT-01 (`eval()`), DT-02 (`count_click`), DT-03 (`SortSanitizer`), DT-05 (`CONVAR`/`@site_domain` thread-safe) e DT-06 (LDAP/Shibboleth/`Calendar::Event`) remediadas com suíte RSpec (92 specs).
- [x] **Lifecycle ZIP de Álbuns (Concluído em `002` e `003`):** Limpeza automática por edição/exclusão e expiração por idade (TTL 1 dia) sob responsabilidade da aplicação.
- [x] **Busca Elasticsearch Ruby 3.3 (Concluído em `BUG-20261208-K4M9`):** `**kwargs`, normalização de paginação e fallback automático para SQL.
- [ ] **Performance pós-produção (`_reversa_refactor/`):** 6 oportunidades de otimização de hotpath registradas em `_reversa_refactor/renderizacao-home-e-news/` (`OPP-20261208-M7K2` a `H2F6`).
- [ ] **Validação com Stakeholder:** Decidir Q-01 (`acadufg`), Q-02 (`views`), Q-03 (`apps.active`) e parte Authlogic de Q-05 em [questions.md](./questions.md).

---

## Histórico de Reclassificações

| De | Para | Afirmação | Evidência |
|----|------|-----------|-----------|
| — | 🟢 | Contagem exata de units na `code-spec-matrix.md` corrigida de 18 para 19 (7 módulos + 12 casos de uso) | Auditoria automática do Revisor sobre `_reversa_sdd/` (2026-12-05) |
| 🔴 | 🟢 | DT-01 (`eval()`), DT-02 (`count_click`), DT-03 (`order` SQL), DT-05 (concorrência) e DT-06 (LDAP/Shibboleth/`Calendar::Event`) remediadas | Feature `001-resolucao-dividas-tecnicas` + verificação direta no código (2026-12-08) |
| 🔴 | 🟢 | GAP-04 (lifecycle/expiração de caches ZIP de álbuns no S3/local) encerrada pela aplicação | Features `002` e `003` (`AlbumZipService`, `CleanupAlbumZipCacheJob`, `PurgeExpiredAlbumZipCachesJob`) (2026-12-08) |
| 🟡 | 🟢 | `API::V1::SitesController#update` atômico em transação; busca dual Elasticsearch/SQL compatibilizada no Ruby 3.3 | Feature `001` e `BUG-20261208-K4M9` (2026-12-08) |
