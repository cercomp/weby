# Login LDAP e Shibboleth (`autenticacao-e-rbac/login-ldap-e-shibboleth`)

> Caso de uso aninhado em `autenticacao-e-rbac/`.

## Visão Geral
Integra o Weby aos provedores corporativos de identidade da UFG: diretório **LDAP/LDAPS** (com seleção de e-mail institucional, vínculo a conta existente ou auto-cadastro) e federação **Shibboleth/CAFe** (via cabeçalhos HTTP e código one-time cross-domain). 🟢

## Responsabilidades
- Autenticar credenciais contra servidor LDAP configurado em `Weby::Settings::Ldap` e cair para banco local em caso de falha. 🟢
- Conduzir o fluxo de primeiro acesso LDAP: vincular conta existente (`POST /link_user`) ou criar nova conta confirmada (`GET /new_user`). 🟢
- Receber callback Shibboleth (`HTTP_SHIB_INETORGPERSON_*`), provisionar usuário se novo e emitir token one-time em `AuthSource` para login no host destino (`/shib_login/:hash`). 🟢

## Regras de Negócio
- Senha enviada no filtro LDAP usa `prefixo + Digest::SHA1.base64digest(password) + sufixo` (`sessions_controller.rb:48`). 🟢
- Vínculo em `link_user` só é permitido quando `user.email == session[:ldap_email]` (`sessions_controller.rb:149`). 🟢
- `force_ldap_login == 'true'` invalida a senha local do usuário após login/vínculo LDAP (`sessions_controller.rb:120-122,154-156`). 🟢
- Token Shibboleth (`source_login`) é limpo (`nil`) imediatamente após o primeiro uso em `shib_login` (`sessions_controller.rb:136`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Autenticar via LDAP/LDAPS com fallback local | Must | Credencial válida no LDAP autentica; se ausente no LDAP, tenta senha local |
| RF-02 | Permitir vínculo (`link_user`) ou criação (`new_user`) no primeiro acesso LDAP | Must | Sessão guarda dados LDAP e conclui criação/vínculo de `AuthSource` |
| RF-03 | Autenticar via headers Shibboleth + redirect `/shib_login/:hash` | Must | Usuário é autenticado e código não pode ser reutilizado |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Suporte a TLS (`encryption: :simple_tls`) no `Net::LDAP` | `app/controllers/sessions_controller.rb:49-57` | 🟢 |
| Segurança | Token Shibboleth de 128 bits (`SecureRandom.hex(16)`) de uso único | `app/controllers/omniauth_callbacks_controller.rb:34`, `sessions_controller.rb:136` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um usuário autenticado no LDAP sem AuthSource vinculado e com conta Weby do mesmo e-mail
Quando envia suas credenciais locais em POST /link_user
Então um AuthSource(ldap) é criado, a sessão LDAP é limpa e o usuário é autenticado

Dado um código Shibboleth já consumido em GET /shib_login/:hash
Quando uma segunda requisição usa o mesmo hash
Então o acesso é negado e o usuário é redirecionado para /login com erro shib_invalid
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Login LDAP e vínculo/auto-cadastro | Must | Provedor principal institucional |
| Login Shibboleth/CAFe | Must | Federação acadêmica |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/controllers/sessions_controller.rb` | `create`, `link_user`, `new_user`, `shib_login` | 🟢 |
| `app/controllers/omniauth_callbacks_controller.rb` | `shibboleth`, `generate_code_for`, `get_vars` | 🟢 |
| `app/models/auth_source.rb` | `AuthSource` | 🟢 |
