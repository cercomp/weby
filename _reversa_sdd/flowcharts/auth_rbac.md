# Fluxograma — Módulo `auth_rbac`

> Gerado pelo **Arqueólogo** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

## Fluxos de Autenticação (Devise, LDAP, Shibboleth) e Verificação RBAC

```mermaid
flowchart TD
    Start["POST /login ou Callback /users/auth/shibboleth"] --> Type{"Provedor de Autenticação"}

    Type -->|Shibboleth CAFe| ShibHdr["Lê headers HTTP_SHIB_INETORGPERSON_*"]
    ShibHdr --> ShibUser["Find or Create User confirmado"]
    ShibUser --> ShibTok["Gera código one-time em AuthSource(shibboleth)"]
    ShibTok --> ShibRedir["Redirect /shib_login/:hash -> sign_in -> zera source_login"]

    Type -->|LDAP configurado| LdapSearch["Net::LDAP search (attr_login + SHA1 base64)"]
    LdapSearch --> LdapFound{"Encontrou no LDAP?"}
    LdapFound -->|Sim| HasSrc{"AuthSource(ldap) existe?"}
    HasSrc -->|Sim| ClearPw["Se force_ldap_login: clear_password! -> sign_in + UserLoginHistory"]
    HasSrc -->|Não| LinkFlow["Sessão LDAP -> link_user (valida email/senha) ou new_user"]
    LdapFound -->|Não| LocalAuth["Fallback banco local: User.find_by_login + valid_password?"]

    Type -->|Sem LDAP| Devise["Devise padrão (login ou email)"]
    Devise --> Legacy{"BCrypt::Errors::InvalidHash?"}
    Legacy -->|Sim| Sha["Valida SHA512 x20 + salt -> re-hash BCrypt"]
    Legacy -->|Não| SignedIn["sign_in + record_login"]
    LocalAuth --> SignedIn
    Sha --> SignedIn

    SignedIn --> Perm["Requisição protegida: check_authorization -> test_permission(ctrl, action)"]
    Perm --> IsAdmin{"user.is_admin?"}
    IsAdmin -->|Sim| Allow["Permitido (200)"]
    IsAdmin -->|Não| RestTheme{"site.restrict_theme e ctrl == skins?"}
    RestTheme -->|Sim| Deny["403 Forbidden (access_denied)"]
    RestTheme -->|Não| LocalAdm{"is_local_admin?(current_site)?"}
    LocalAdm -->|Sim| Allow
    LocalAdm -->|Não| CheckMap{"@current_rights[ctrl][action] == true?"}
    CheckMap -->|Sim| Allow
    CheckMap -->|Não| Deny
```
