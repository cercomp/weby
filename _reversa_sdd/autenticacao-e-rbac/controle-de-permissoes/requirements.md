# Controle de Permissões (`autenticacao-e-rbac/controle-de-permissoes`)

> Caso de uso aninhado em `autenticacao-e-rbac/`.

## Visão Geral
Carrega o catálogo unificado de permissões (`rights.yml` do core + engines), semeia papéis padrão por site (`roles.yml`) e autoriza cada ação administrativa via `ApplicationController#test_permission`. 🟢

## Responsabilidades
- Consolidar permissões de controllers do core e das 5 engines no boot (`Weby::Rights`). 🟢
- Semear papéis padrão (`Gestor`, `Gerente`, `Editor-Chefe`, `Redator`) na criação de sites (`Weby::Rights.seed_roles`). 🟢
- Avaliar `test_permission(ctrl, action)` respeitando hierarquia: Superadmin > `restrict_theme` > Admin Local > `@current_rights`. 🟢

## Regras de Negócio
- Papéis globais (`site_id IS NULL`) somam-se aos papéis locais do site atual (`application_controller.rb:357-363`). 🟢
- `site.restrict_theme == true` remove `'skins'` de `Weby::Rights.permissions(site)` e bloqueia `ctrl == 'skins'` mesmo para Admin Local (`application_controller.rb:51`, `rights.rb:15`). 🟢
- Admin Local é identificado pelo literal `permissions == 'Admin'` (`role.rb:10`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Carregar e mesclar `rights.yml` do core e de todas as engines | Must | `Weby::Rights.actions(ctrl, right)` resolve ações de core e engines |
| RF-02 | Avaliar autorização em todo controller admin via `check_authorization` | Must | Retorna 403 HTML ou JSON `{errors: [...]}` quando negado |
| RF-03 | Semear papéis padrão ao criar um novo portal | Should | Novo site recebe `Gestor`, `Gerente`, `Editor-Chefe` e `Redator` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Negação por padrão (`return false unless current_user`, `.fetch(..., false)`) | `app/controllers/application_controller.rb:48-56` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um Admin Local de um site com restrict_theme = true
Quando tenta acessar /admin/skins
Então test_permission retorna false e o controller responde 403 Forbidden

Dado um usuário com papel global contendo pages.edit
Quando edita uma página em qualquer site ativo
Então test_permission retorna true e a ação prossegue
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Motor `Weby::Rights` e `test_permission` | Must | Usado em todos os controllers administrativos |
| Seed de papéis padrão (`roles.yml`) | Should | Facilita onboarding de novos portais |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `lib/weby/rights.rb` | `Weby::Rights` | 🟢 |
| `lib/weby/config/rights.yml`, `roles.yml` | Catálogo de permissões e papéis | 🟢 |
| `app/models/role.rb` | `Role#permissions_hash` | 🟢 |
| `app/controllers/application_controller.rb` | `check_authorization`, `test_permission`, `current_roles_assigned` | 🟢 |
