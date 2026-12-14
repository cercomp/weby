# Provisionamento de Sites via API, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| POST | `/api/v1/sites` | `{site, managers, theme}` | `{data: Site}` ou `{error, message}` | 200, 401, 403 |
| PATCH/PUT | `/api/v1/sites/:id` | `{site?, managers?}` | `{data: Site}` | 200, 401, 403 |
| DELETE | `/api/v1/sites/:id` | `id` | `{msg}` | 200, 400, 401, 404 |

## Fluxo Principal
1. `create` instancia `Site.new(site_params)` e abre `ActiveRecord::Base.transaction`. 🟢
2. Valida `params[:managers]` e `Weby::Themes.theme(params[:theme])`; salva site; cria `admin_role` e associa `managers`; cria `Skin` ativa e chama `theme.populate(skin, user: managers.first)`. 🟢
3. Fora da transação chama `Weby::Rights.seed_roles(site.id)` e renderiza `{data: site}`. 🟢

## Fluxos Alternativos
- **Exclusão falha (`ActiveRecord::RecordNotDestroyed`):** retorna HTTP `400` com `site.errors.full_messages`. 🟢

## Dependências
- `Site`, `User`, `Role`, `Skin`, `Weby::Themes`, `Weby::Rights`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| `Weby::Rights.seed_roles` executado após commit da transação de criação | `app/controllers/api/v1/sites_controller.rb:21-22` | 🟢 |

## Estado Interno
- Stateless no controller; persiste em `sites`, `roles`, `roles_users`, `skins`, `components`, `menus`. 🟢

## Observabilidade
- Erros de validação devolvidos em JSON `{error, message}`. 🟢

## Riscos e Lacunas
- 🟢 Remediado (`001`): `API::V1::SitesController#update` executa validação de `managers`, atualização de `local_admin` e `site.update(site_params)` dentro de `ActiveRecord::Base.transaction` com rollback integral em erro, mantendo `authenticate_app` compatível (Q-03).
