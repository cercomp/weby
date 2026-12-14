# Fluxograma — Módulo `api_v1`

> Gerado pelo **Arqueólogo** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

## Autenticação de Aplicação e Provisionamento de Site via API REST v1

```mermaid
flowchart TD
    Req["Request /api/v1/* (JSON)"] --> Domain{"Weby::GlobalDomain?"}
    Domain -->|Não| R404["Rota não casada (404)"]
    Domain -->|Sim| Auth["before_action :authenticate_app"]
    Auth --> Lookup["App.find_by(api_token, code) (nota: não checa campo active)"]
    Lookup --> Valid{"@app encontrado?"}
    Valid -->|Não| R401["401 Unauthorized {success: false}"]
    Valid -->|Sim| Route{"Recurso solicitado"}

    Route -->|POST /api/v1/sites| Tx["ActiveRecord::Base.transaction"]
    Tx --> Checks{"managers válidos e theme encontrado?"}
    Checks -->|Não| Rollback["Rollback -> 403 com erros"]
    Checks -->|Sim| CreateSite["site.save! -> cria local_admin -> associa managers -> cria Skin ativa -> theme.populate"]
    CreateSite --> SeedRoles["Weby::Rights.seed_roles(site.id)"]
    SeedRoles --> R200["200 JSON {data: site}"]

    Route -->|GET/POST/PATCH pages, menu_items, components, lookups| Exec["Executa operação e serializa com ActiveModel::Serializers"]
    Exec --> R200
```
