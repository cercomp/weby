# Adendo: Filtros e Melhorias na Administração Global de Usuários

> Identificador: `005-filtros-admin-usuarios`
> Data: `2026-12-10`
> Cenário: `legado`

## Vigência

Vigente desde 2026-12-10.

## Resumo da entrega

Esta entrega evolui a administração global de usuários (`/admin/users`) para superadministradores, substituindo a busca simples por uma barra de 5 filtros combináveis (`role_filter`, `status_filter`, `auth_filter`, `site_id`, `last_access_filter`) via subconsultas `EXISTS`/`NOT EXISTS`, busca por nome completo (`first_name + last_name`), 5 cards clicáveis de resumo em query agregada única, tabela enriquecida com selos de origem/bloqueio/sites/último acesso e trava de segurança impedindo auto-remoção de `is_admin`. Todas as `9/9` ações do `actions.md` foram concluídas e validadas (`18 examples, 0 failures`).

## Impacto por artefato da extração

| Artefato | Seção | Tipo de impacto | Delta |
|---|---|---|---|
| `_reversa_sdd/architecture.md` | `#1-visao-arquitetural-geral` | `componente-novo` | Novo serviço `Weby::AdminUsersFilter` (`lib/weby/admin_users_filter.rb`) centraliza filtragem combinável (`EXISTS`/`NOT EXISTS`), whitelist de ordenação, contadores agregados e guarda `can_toggle?` |
| `_reversa_sdd/code-analysis.md` | `#22-modelo-rbac-multi-tenant-role-webyrights-applicationcontrollertest_permission` | `regra-alterada` | `Admin::UsersController#index` passa a usar `Weby::AdminUsersFilter`, `includes(:roles, :auth_sources)`, cards de resumo e ordenação whitelisted; `toggle_attribute!` restringe campos a `%w[confirmed_at is_admin]` e bloqueia auto-remoção de `is_admin` |
| `_reversa_sdd/autenticacao-e-rbac/design.md` | `#interface` | `regra-alterada` | `User.login_or_name_like` passa a normalizar espaços e casar também nome completo concatenado (`COALESCE(first_name,'') \|\| ' ' \|\| COALESCE(last_name,'')`) |
| `_reversa_sdd/code-analysis.md` | `#11-resolucao-multi-tenant-webysubdomain-e-applicationcontrollercurrent_site` | `regra-alterada` | `ApplicationHelper#append_url_params` passa a preservar `:role_filter`, `:auth_filter`, `:site_id` e `:last_access_filter` em `sortable` e `per_page_links` |
| `_reversa_sdd/autenticacao-e-rbac/requirements.md` | `#requisitos-funcionais` | `regra-nova` | Tela `/admin/users` passa a exibir 5 cards clicáveis de resumo, 5 filtros combináveis com auto-submit, botão "Limpar filtros", coluna ordenável de último acesso, selos `LDAP`/`CAFe`/`Local`/`Bloqueado`, contagem de sites e toggle desabilitado na linha do próprio `current_user` |
| `_reversa_sdd/domain.md` | `#22-autenticacao-contas-e-seguranca` | `regra-nova` | Superadministrador logado não pode revogar acidentalmente o próprio status `is_admin` pela ação rápida da listagem nem pelo endpoint `toggle` |

## Regras sob vigilância

- `RW-01`, `RW-02`, `RW-03`, `RW-04` — ver `_reversa_forward/005-filtros-admin-usuarios/regression-watch.md`.

## Fontes

- `_reversa_forward/005-filtros-admin-usuarios/requirements.md`
- `_reversa_forward/005-filtros-admin-usuarios/roadmap.md`
- `_reversa_forward/005-filtros-admin-usuarios/actions.md`
- `_reversa_forward/005-filtros-admin-usuarios/progress.jsonl`
- `_reversa_forward/005-filtros-admin-usuarios/legacy-impact.md`
- `_reversa_forward/005-filtros-admin-usuarios/regression-watch.md`
