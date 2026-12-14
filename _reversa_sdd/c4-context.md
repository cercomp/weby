# Diagrama C4 — Nível 1: Contexto — Weby

> Gerado pelo **Arquiteto** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

```mermaid
flowchart TB
    Visitante["Visitante / Comunidade (Navegador Web)"]
    Editor["Redator / Editor-Chefe / Gestor (Admin do Site)"]
    SuperAdmin["Superadministrador do Cercomp (Admin Global)"]
    SistemasExt["Sistemas Institucionais Externos (Clientes API v1)"]

    Weby["Weby CMS Multi-Site (Rails 8.1 / Ruby 3.3)"]

    LDAP["LDAP Institucional (UFG)"]
    Shib["Shibboleth / CAFe (SSO Federado)"]
    S3["Object Storage S3 / Ceph (Uploads, Álbuns, Assets)"]
    SMTP["Servidor SMTP (E-mails e Newsletters)"]
    Elastic["Elasticsearch (Busca Full-Text Opcional)"]
    Rollbar["Rollbar (Monitoramento de Erros)"]

    Visitante -->|"HTTPS: consulta portais, galerias, download ZIP"| Weby
    Editor -->|"HTTPS: gestão editorial, menus, álbuns, notícias"| Weby
    SuperAdmin -->|"HTTPS: gestão de sites, temas, usuários, settings"| Weby
    SistemasExt -->|"HTTPS JSON (weby-api-token): provisiona sites/conteúdo"| Weby

    Weby -->|"LDAPS / LDAP: autenticação corporativa"| LDAP
    Shib -->|"HTTPS Headers (HTTP_SHIB_*): SSO federado"| Weby
    Weby -->|"HTTPS S3 API / Presigned URLs"| S3
    Weby -->|"SMTP: notificações, feedback, newsletters"| SMTP
    Weby -->|"HTTP JSON: indexação e pesquisa"| Elastic
    Weby -->|"HTTPS JSON: exceções 500 (produção)"| Rollbar
```
