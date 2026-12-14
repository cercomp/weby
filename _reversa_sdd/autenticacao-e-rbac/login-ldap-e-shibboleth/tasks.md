# Login LDAP e Shibboleth, Tarefas de Implementação

## Pré-requisitos
- [ ] Configurações `Weby::Settings::Ldap` e `Weby::Settings::Cafe` disponíveis

## Tarefas
- [ ] T-01, Corrigir `mail.match` → `ldap_email.match` na seleção de `best_email` LDAP
  - Origem no legado: `app/controllers/sessions_controller.rb:96-103`
  - Critério de pronto: Teste unitário cobrindo `eduperson` + `email_domain` passando sem `NameError`
  - Confiança: 🟢

- [ ] T-02, Substituir `password: "User#{rand(999999)}"` no callback Shibboleth por senha aleatória segura e validar `back_url`
  - Origem no legado: `app/controllers/omniauth_callbacks_controller.rb:6-14`, `app/controllers/sessions_controller.rb:137`
  - Critério de pronto: Novos usuários Shibboleth recebem `A#{SecureRandom.hex(32)}` e `back_url` é validado
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Mock `Net::LDAP` cobrindo sucesso com vínculo, primeiro acesso (`link_user`/`new_user`) e fallback local
- [ ] TT-02, Teste de integração do callback Shibboleth + consumo único em `/shib_login/:hash`

## Ordem Sugerida
1. T-01 → T-02 → TT-01/TT-02

## Lacunas Pendentes (🔴)
Nenhuma lacuna aberta.
