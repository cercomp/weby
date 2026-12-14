# Controle de Permissões, Tarefas de Implementação

## Pré-requisitos
- [ ] Tabelas `roles` e `roles_users` + arquivos `rights.yml` (core e engines)

## Tarefas
- [ ] T-01, Migrar `Role#permissions_hash` e `Weby::Rights.seed_roles` de Ruby Hash string (`eval`) para `JSON.parse`/`to_json`
  - Origem no legado: `app/models/role.rb:12-14`, `lib/weby/rights.rb:32-47`
  - Critério de pronto: Zero uso de `eval` na resolução de permissões
  - Confiança: 🟢

- [ ] T-02, Garantir cobertura de testes para todas as combinações de hierarquia RBAC incluindo `restrict_theme` e permissões de engines
  - Origem no legado: `app/controllers/application_controller.rb:48-56,399-413`
  - Critério de pronto: Todos os cenários da matriz `permissions.md` verificados via RSpec
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar superadmin, admin local, papel global, papel local, `restrict_theme` e usuário sem papel (403)

## Ordem Sugerida
1. T-01 → T-02 → TT-01

## Lacunas Pendentes (🔴)
- Q-05: Confirmar se há leitor externo da coluna textual `roles.permissions`
