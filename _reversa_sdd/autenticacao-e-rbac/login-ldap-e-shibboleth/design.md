# Login LDAP e Shibboleth, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| POST | `/login` | `user[auth]`, `user[password]` | Redirect ou render `:new` (confirmação LDAP) | 200, 302 |
| POST | `/link_user` | `user[auth]`, `user[password]` | Redirect | 302 |
| GET | `/new_user` | sessão LDAP | Redirect | 302 |
| GET | `/users/auth/shibboleth/callback` | headers `HTTP_SHIB_INETORGPERSON_*` | Redirect para `shib_login_url` | 302 |
| GET | `/shib_login/:hash` | `hash`, `back_url` | Redirect autenticado ou `/login` | 302 |

## Fluxo Principal
1. **LDAP:** abre `Net::LDAP` com credenciais de serviço (`ldap.account`/`account_password`), filtra por `attr_login` + `attr_password` (SHA1 Base64); se achar e tiver `AuthSource`, faz `sign_in`; se não tiver `AuthSource`, extrai `best_email` e renderiza tela de vínculo/criação. 🟢
2. **Shibboleth:** lê headers, busca ou cria `User` por `email`, grava `SecureRandom.hex(16)` em `AuthSource(source_type: 'shibboleth')` e redireciona para `Cafe.login_host/shib_login/:hash`. 🟢

## Fluxos Alternativos
- **Colisão de login no `new_user`:** acrescenta sufixo `"1"` se `User.exists?(login: session[:ldap_login])` (`sessions_controller.rb:173`). 🟢
- **Cancelamento de vínculo (`?cancel_ldap=true`):** limpa chaves `session[:ldap_*]` (`sessions_controller.rb:26-27`). 🟢

## Dependências
- `net-ldap`, `omniauth-shibboleth`, `Weby::Settings::Ldap`, `Weby::Settings::Cafe`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Validação LDAP via search por atributo de senha hashado em vez de bind direto do usuário | `app/controllers/sessions_controller.rb:48,67-68` | 🟢 |
| Provisionamento JIT no callback Shibboleth redirecionando novo usuário para `edit_profile_path` | `app/controllers/omniauth_callbacks_controller.rb:19-20` | 🟢 |

## Estado Interno
- Chaves de sessão `ldap_login`, `ldap_first_name`, `ldap_last_name`, `ldap_email`, `ldap_type`. 🟢
- Tabela `auth_sources` (`source_type`, `source_login`, `user_id`). 🟢

## Observabilidade
- `UserLoginHistory.create` com IP, browser e SO em todos os caminhos de sucesso. 🟢

## Riscos e Lacunas
- 🟢 Bug latente em `sessions_controller.rb:100`: `mail.match(...)` (variável indefinida; deveria ser `ldap_email`).
- 🟢 Senha previsível `User#{rand(999999)}` para usuários criados via Shibboleth (`omniauth_callbacks_controller.rb:8`).
- 🟡 `shib_login` não impõe TTL no token `source_login` caso o usuário abandone o redirect.
