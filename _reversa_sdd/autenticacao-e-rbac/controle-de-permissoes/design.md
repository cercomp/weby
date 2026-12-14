# Controle de Permissões, Design Técnico

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `Weby::Rights.permissions` | `(site = nil)` | `Hash` | Omite `'skins'` se `site.restrict_theme` |
| `Weby::Rights.actions` | `(controller, permission)` | `Array<String>` | Mapeia direito lógico para actions Rails |
| `Weby::Rights.seed_roles` | `(site_id = nil)` | `void` | Cria papéis de `roles.yml` |
| `ApplicationController#test_permission` | `(ctrl, action)` | `Boolean` | Avalia hierarquia RBAC |

## Fluxo Principal
1. No boot, `Weby::Rights` lê `lib/weby/config/rights.yml` e mescla `vendor/engines/*/lib/weby/config/rights.yml` em `@@rights`. 🟢
2. Em cada request, `set_global_vars` itera `current_roles_assigned` (ignorando `permissions == "Admin"`), chama `role.permissions_hash` e popula `@current_rights[controller][action] = true`. 🟢
3. `check_authorization` chama `test_permission(self, action_name)`; se falso, renderiza `admin/access_denied` (403) ou JSON 403. 🟢

## Fluxos Alternativos
- **Controller namespaced (ex.: `sites/admin/pages`):** `test_permission` extrai `controller_name` ou último segmento após `/` (`application_controller.rb:53-54`). 🟢

## Dependências
- `Role`, `User`, `Site`, arquivos `rights.yml` e `roles.yml`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Armazenamento de permissões como string de Hash Ruby lida via `eval()` | `app/models/role.rb:13`, `lib/weby/rights.rb:36-44` | 🟢 |

## Estado Interno
- `@@rights` carregado estaticamente no boot; `@current_rights` reconstruído por requisição. 🟢

## Observabilidade
- Falhas de autorização retornam HTTP 403 (sem log dedicado em `ActivityRecord`). 🟢

## Riscos e Lacunas
- 🔴 `Role#permissions_hash` usa `eval()` — crítico substituir por JSON seguro (DT-01 / Q-05).
