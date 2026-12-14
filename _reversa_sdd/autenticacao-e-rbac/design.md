# Autenticação e RBAC, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| GET / POST | `/login` | `user[auth]`, `user[password]` | Sessão / Redirect | 200, 302 |
| GET / DELETE | `/logout` | `back_url` (opcional) | Sessão encerrada / 204 JSON | 302, 204 |
| POST | `/link_user` | `user[auth]`, `user[password]` + sessão LDAP | Vincula `AuthSource` e autentica | 302 |
| GET | `/new_user` | sessão LDAP | Cria `User` + `AuthSource` e autentica | 302 |
| GET | `/shib_login/:hash` | `hash`, `back_url` | Autentica via token one-time | 302 |
| GET / POST | `/signup`, `/forgot_password`, `/reset_password` | dados Devise + Captcha | Fluxos Devise | 200, 302 |

## Fluxo Principal
1. `SessionsController#create` verifica `Weby::Settings::Ldap.host`: se ausente, delega ao Devise (`find_first_by_auth_conditions` + `valid_password?`); se presente, pesquisa no LDAP e aplica vínculo/criação ou fallback local. 🟢
2. `OmniauthCallbacksController#shibboleth` lê headers `HTTP_SHIB_INETORGPERSON_*`, localiza/cria `User`, gera token `SecureRandom.hex(16)` em `AuthSource` e redireciona para `shib_login_url`. 🟢
3. Em toda requisição autenticada, `ApplicationController#set_global_vars` carrega `current_roles_assigned` (`site_id IS NULL OR site_id = @site.id`) e expande `@current_rights[controller][action] = true`. 🟢
4. Controllers administrativos chamam `before_action :require_user` e `before_action :check_authorization` → `test_permission(self, action_name)`. 🟢

## Fluxos Alternativos
- **Hash legado Authlogic:** `User#valid_password?` resgata `BCrypt::Errors::InvalidHash`, valida 20 iterações de SHA512 com `password_salt` e atualiza a senha para BCrypt. 🟢
- **Logout sem CSRF:** `skip_before_action :verify_authenticity_token, only: [:destroy]` permite logout GET/DELETE de subdomínios com redirecionamento via `back_url` (`allow_other_host: true`). 🟢

## Dependências
- `devise 5.0.4`, `omniauth-shibboleth`, `net-ldap`, `simple_captcha2`, `useragent`. 🟢
- `Weby::Settings::Ldap`, `Weby::Settings::Cafe`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Permissões agregadas de `rights.yml` do core + `vendor/engines/*/lib/weby/config/rights.yml` no boot | `lib/weby/rights.rb:5-12` | 🟢 |
| Papel de Admin Local identificado por string literal `permissions == 'Admin'` | `app/models/role.rb:10`, `app/models/site.rb:157` | 🟢 |
| Token one-time em `auth_sources.source_login` para atravessar domínios no SSO Shibboleth | `app/controllers/omniauth_callbacks_controller.rb:23-27`, `sessions_controller.rb:131-142` | 🟢 |

## Estado Interno
- Sessão temporária de vínculo LDAP: `session[:ldap_login]`, `:ldap_first_name`, `:ldap_last_name`, `:ldap_email`, `:ldap_type`. 🟢
- `@current_rights` recalculado em memória a cada requisição. 🟢

## Observabilidade
- `UserLoginHistory` persiste IP, browser e SO em cada login. 🟢
- `Rails.logger.info` quando um usuário migra de hash Authlogic para BCrypt (`user.rb:167`). 🟢

## Riscos e Lacunas
- 🔴 `Role#permissions_hash` executa `eval(permissions.to_s)` a cada requisição (`app/models/role.rb:13`) (DT-01).
- 🟢 Bug em `sessions_controller.rb:100`: `mail.match(...)` usa variável inexistente (deveria ser `ldap_email`) (DT-06).
- 🟢 `OmniauthCallbacksController#shibboleth:8` gera senha fraca `"User#{rand(999999)}"` em vez de `SecureRandom` (e `back_url` no logout aceita `allow_other_host: true` sem whitelist — potencial open redirect).
- 🟢 `auth_sources` não possui Foreign Key nem índice em `(source_type, source_login)`.
