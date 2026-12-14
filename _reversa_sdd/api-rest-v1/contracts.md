# API REST v1, Contratos Externos (`contracts.md`)

> Contrato completo em formato OpenAPI 3.0.1 disponível em [../openapi/weby-api-v1.yaml](../openapi/weby-api-v1.yaml). 🟢

## Autenticação Obrigatória
- Header `weby-app-code`: código identificador do sistema cliente (`apps.code`)
- Header `weby-api-token`: token de API (`apps.api_token`)
- Erro de autenticação: `401 Unauthorized` → `{"success": false, "error": "..."}`

## Resumo dos Endpoints

| Recurso | Métodos | Observações de Contrato |
|---------|---------|-------------------------|
| `/api/v1` | `GET` | Discovery de URLs (público — sem `authenticate_app`) |
| `/api/v1/sites` | `GET`, `POST` | `POST` exige `managers: [int]`, `theme: string`, `site: {name, title, locale_ids, ...}` |
| `/api/v1/sites/{id}` | `GET`, `PATCH`, `PUT`, `DELETE` | `PATCH`/`PUT` com `managers` substitui integralmente os `local_admin` do site |
| `/api/v1/pages` / `/{id}` | `GET`, `POST`, `PATCH`, `PUT` | Aceita `i18ns_attributes` (título/texto por `locale_id`) |
| `/api/v1/menus` | `GET` | Filtra por `?id=<site_id>` |
| `/api/v1/menu_items` / `/{id}` | `GET`, `POST`, `PATCH`, `PUT` | Filtra por `?id=<menu_id>`; suporta `parent_id`, `url`, `publish`, `i18ns_attributes` |
| `/api/v1/components` / `/{id}` | `GET`, `PUT` | Lista por `?id=<site_id>`; `PUT` altera `publish` |
| `/api/v1/locales`, `/themes`, `/groupings` | `GET` | Catálogos de apoio ao provisionamento |
| `/api/v1/users/find` | `GET` | Lookup por `?email=` ou `?login=` |
