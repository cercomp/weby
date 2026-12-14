# API REST v1, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| GET | `/api/v1` | — | Mapa JSON de endpoints | 200 |
| GET / POST / PATCH / DELETE | `/api/v1/sites(/:id)` | `site`, `managers[]`, `theme` | JSON Site / `data` | 200, 400, 401, 403, 404 |
| GET / POST / PATCH / PUT | `/api/v1/pages(/:id)` | `id_site`, `page` + `i18ns_attributes` | JSON Page(s) | 200, 401, 403, 404 |
| GET / POST / PATCH / PUT | `/api/v1/menu_items(/:id)` | `id` (menu), `menu_item` | JSON MenuItem(s) | 200, 401, 403 |
| GET / PUT | `/api/v1/components(/:id)` | `id`, `publish` | JSON Component(s) | 200, 401 |
| GET | `/api/v1/{locales,themes,groupings,menus}` | `id` (para `menus`) | Listas JSON | 200, 401 |
| GET | `/api/v1/users/find` | `email` ou `login` | JSON User | 200, 401, 404 |

## Fluxo Principal
1. Roteador casa `/api/v1/*` sob `Weby::GlobalDomain` com `defaults: {format: :json}`. 🟢
2. `before_action :authenticate_app` busca `App.find_by(api_token: token, code: code)`. 🟢
3. Controllers executam operações de domínio e serializam respostas via `ActiveModel::Serializers` (adapter `:json`) ou `to_json(include: ...)`. 🟢
4. Rotas desconhecidas sob `/api/*` caem em `api#not_found`. 🟢

## Fluxos Alternativos
- **Falha de validação em `POST /api/v1/sites`:** faz rollback da transação e retorna HTTP `403` (Nota: legado usa `403` em vez de `422`). 🟢

## Dependências
- `active_model_serializers`, `rswag`/`rswag-specs`, `App`, `Site`, `User`, `Page`, `Menu`, `MenuItem`, `Component`, `Weby::Themes`, `Weby::Rights`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Autenticação baseada em par `(code, api_token)` por aplicação consumidora | `app/controllers/api/v1/base_controller.rb:24-29`, `swagger/v1/swagger.yaml:486-499` | 🟢 |
| Contrato OpenAPI versionado em `swagger/v1/swagger.yaml` gerado por `rswag-specs` | `spec/requests/api/v1/`, `swagger/v1/swagger.yaml` | 🟢 |

## Estado Interno
- Stateless (autenticação por header/param em toda chamada). 🟢

## Observabilidade
- Logs padrão Rails + `request_id`. Sem `ActivityRecord` próprio nas mutações de API (pois não há `current_user`). 🟢

## Riscos e Lacunas
- 🔴 `authenticate_app` não verifica `active: true` na tabela `apps` (DT-04 / Q-03).
- 🟢 Aceitar `weby_api_token` em query string pode vazar segredos em logs de proxy reverso (`base_controller.rb:25-26`).
- 🟢 `SitesController#destroy` permite que qualquer `App` autenticado apague permanentemente qualquer site (`site.unscoped_destroy!`).
