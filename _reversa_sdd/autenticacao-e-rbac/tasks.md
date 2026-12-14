# Autenticação e RBAC, Tarefas de Implementação

## Pré-requisitos
- [ ] Tabelas `users`, `roles`, `roles_users`, `auth_sources`, `user_login_histories`, `simple_captcha_data`
- [ ] Settings de LDAP e CAFe configuráveis em `settings`

## Tarefas
- [ ] T-01, Substituir `eval()` em `Role#permissions_hash` por `JSON.parse` com suporte transitório ao formato antigo
  - Origem no legado: `app/models/role.rb:12-14`, `lib/weby/rights.rb:32-47`
  - Critério de pronto: Permissões lidas sem `eval`; todos os specs de RBAC verdes
  - Confiança: 🟢

- [ ] T-02, Corrigir bug `mail.match` → `ldap_email.match` no fluxo LDAP e endurecer senha gerada no Shibboleth (`SecureRandom.hex(32)`)
  - Origem no legado: `app/controllers/sessions_controller.rb:100`, `app/controllers/omniauth_callbacks_controller.rb:8`
  - Critério de pronto: Seleção de e-mail LDAP com `eduperson` não lança `NameError`; novos usuários Shibboleth recebem senha criptograficamente forte
  - Confiança: 🟢

- [ ] T-03, Validar `back_url` no logout contra domínios cadastrados no Weby (mitigação de open redirect) e adicionar expiração curta no token one-time Shibboleth
  - Origem no legado: `app/controllers/sessions_controller.rb:18-19,131-142`
  - Critério de pronto: `back_url` externo não cadastrado cai no `root_path`; tokens Shibboleth expiram após uso ou TTL
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar login Devise (login/email), migração Authlogic, bloqueio `lockable` e `UserLoginHistory`
- [ ] TT-02, Testar fluxo LDAP (sucesso, vínculo `link_user`, `new_user`, fallback local, `force_ldap_login`)
- [ ] TT-03, Testar callback Shibboleth + consumo one-time em `/shib_login/:hash` (segunda tentativa falha)
- [ ] TT-04, Testar matriz RBAC (superadmin, admin local com/sem `restrict_theme`, papéis globais + locais)

## Tarefas de Migração de Dados
- [ ] TM-01, Adicionar índice em `auth_sources(source_type, source_login)` e FK para `users`
- [ ] TM-02, Migrar `roles.permissions` (exceto `'Admin'`) de Ruby Hash string para JSON (pendente Q-05)

## Ordem Sugerida
1. T-01 → T-02 → T-03 → TM-01/TM-02 → TT-01..TT-04

## Lacunas Pendentes (🔴)
- Q-05: Confirmar se ainda há contas Authlogic ativas sem login recente e se `roles.permissions` pode ser migrado para JSON
