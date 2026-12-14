# Autenticação e RBAC (`autenticacao-e-rbac`)

> Módulo de topo correspondente a `auth_rbac` (`granularity: hybrid`).

## Visão Geral
Gerencia identidade, autenticação multi-provedor (Devise local, migração Authlogic, LDAP institucional e SSO Shibboleth/CAFe), registro de histórico de logins (`UserLoginHistory`), perfis de usuário e autorização granular multi-tenant baseada em papéis (`Role`, `Weby::Rights`). 🟢

## Responsabilidades
- Autenticar usuários via banco local (`login` ou `email`), LDAP institucional (com vínculo/criação de conta) e Shibboleth/CAFe via token one-time. 🟢
- Manter compatibilidade transparente com senhas legadas Authlogic (SHA512×20 → BCrypt). 🟢
- Controlar permissões por site e globais combinando superadmin, admin local e papéis customizados derivados de `rights.yml` (core + engines). 🟢
- Proteger cadastro/recuperação com confirmação de e-mail, bloqueio por tentativas (`lockable`) e `SimpleCaptcha`. 🟢

## Regras de Negócio
- `email` e `login` são únicos (case-insensitive); `email` é normalizado em minúsculas no `before_save` (`app/models/user.rb:25,36,193-195`). 🟢
- Senhas exigem >= 4 caracteres contendo dígito, letra maiúscula e letra minúscula (`app/models/user.rb:29-34`). 🟢
- Login com LDAP configurado tenta LDAP primeiro (SHA1 Base64) e faz fallback para senha local em caso de falha (`app/controllers/sessions_controller.rb:39-85`). 🟢
- Se `ldap.force_ldap_login == 'true'`, toda autenticação LDAP bem-sucedida randomiza a senha local (`clear_password!`) (`sessions_controller.rb:120-122`). 🟢
- Autores de páginas, arquivos, notícias, banners ou eventos não podem ser excluídos (`dependent: :restrict_with_error`) (`app/models/user.rb:12-17`). 🟢
- `site.restrict_theme == true` bloqueia `skins` inclusive para administradores locais, permitindo apenas superadmins (`application_controller.rb:50-52`). 🟢
- Confirmar se ainda há contas Authlogic pendentes de migração e se `roles.permissions` pode deixar de usar `eval()` (`questions.md` Q-05). 🔴

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Autenticar via login ou e-mail com Devise + migração transparente de hash Authlogic | Must | Usuário loga com `login` ou `email`; hash legado é atualizado para BCrypt |
| RF-02 | Autenticar via LDAP institucional com fluxo de vínculo (`link_user`) ou auto-cadastro (`new_user`) | Must | Usuário LDAP vincula conta de mesmo e-mail ou cria conta confirmada; grava `AuthSource` |
| RF-03 | Autenticar via Shibboleth/CAFe trocando código temporário em `shib_login/:hash` | Must | Callback gera código único, redireciona para host destino, autentica e anula o código |
| RF-04 | Avaliar permissões RBAC multi-tenant (`test_permission`) combinando papéis globais e do site | Must | Permite ações autorizadas nos papéis do usuário e retorna 403 nas demais |
| RF-05 | Registrar histórico de logins (`UserLoginHistory`: IP, browser, plataforma) | Should | Todo login bem-sucedido cria registro auditável em `user_login_histories` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Bloqueio por tentativas inválidas e confirmação por e-mail (Devise `lockable`/`confirmable`) | `app/models/user.rb:2-3` | 🟢 |
| Segurança | Suporte a LDAPS (`encryption: :simple_tls`) | `app/controllers/sessions_controller.rb:49-57` | 🟢 |
| Segurança | Limpeza completa de sessão (`reset_session` + `clear_ldap_session!`) no logout | `app/controllers/sessions_controller.rb:11-15` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um usuário com papel "Redator" no site A e sem papéis no site B
Quando acessa edição de páginas no site A
Então o acesso é permitido (200)
E quando tenta acessar o admin do site B ou /admin/skins com restrict_theme=true
Então o sistema retorna 403 Forbidden
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Autenticação Devise + RBAC multi-tenant | Must | Barreira de segurança de todo o painel administrativo |
| Integração LDAP e Shibboleth/CAFe | Must | Provedores corporativos da UFG |
| Histórico de logins (`UserLoginHistory`) | Should | Auditoria de acesso |
| Fallback Authlogic SHA512×20 | Could | Legado de migração histórica (validar remoção em Q-05) |

## Casos de Uso Aninhados
- [login-ldap-e-shibboleth/](./login-ldap-e-shibboleth/requirements.md) — Fluxos detalhados de autenticação LDAP e SSO CAFe
- [controle-de-permissoes/](./controle-de-permissoes/requirements.md) — Motor `Weby::Rights`, papéis padrão e restrição de tema

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/models/user.rb` | `User` | 🟢 |
| `app/models/role.rb` | `Role` | 🟢 |
| `app/models/auth_source.rb` | `AuthSource` | 🟢 |
| `app/controllers/sessions_controller.rb` | `SessionsController` | 🟢 |
| `app/controllers/omniauth_callbacks_controller.rb` | `OmniauthCallbacksController` | 🟢 |
| `lib/weby/rights.rb` | `Weby::Rights` | 🟢 |
