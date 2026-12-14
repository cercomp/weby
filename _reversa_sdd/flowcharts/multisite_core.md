# Fluxograma — Módulo `multisite_core`

> Gerado pelo **Arqueólogo** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

## Resolução Multi-Tenant, Carregamento de Contexto e Buffer de Visualizações

```mermaid
flowchart TD
    Req["HTTP Request chega ao Rails"] --> Ext{"is_external_site?(request)?"}
    Ext -->|Sim| FindExt["Subdomain.find_external_site(host)"]
    Ext -->|Não| SubMatch{"Subdomain.matches?(request)?"}
    SubMatch -->|Sim| FindSub["Subdomain.find_site (1 ou 2 níveis / root_site)"]
    SubMatch -->|Não| Global["GlobalDomain: catálogo sites#index, /admin global ou /api/v1"]

    FindExt --> SiteFound{"@site encontrado?"}
    FindSub --> SiteFound
    SiteFound -->|Não| R404["render_404 (404)"]
    SiteFound -->|Sim| Globals["set_global_vars: Weby::Cache, @current_rights, @global_menus (cache 30m), @global_components"]

    Globals --> Maint{"maintenance_mode == true e admin não-superadmin?"}
    Maint -->|Sim| RMaint["Render errors/maintenance"]
    Maint -->|Não| Action["Executa Action do Controller"]

    Action --> After["after_action: weby_clear + count_view"]
    After --> SkipView{"Admin, status!=200 ou Bot?"}
    SkipView -->|Sim| Done["Resposta finalizada"]
    SkipView -->|Não| HasRedis{"Weby.redis disponível?"}
    HasRedis -->|Sim| Pipe["Redis pipeline HINCRBY (sites/pages/albums/photos/news/events)"]
    Pipe --> Lock{"SET weby:views:sync_scheduled NX EX 300?"}
    Lock -->|Adquirido| Enq["SyncViewsJob.perform_later (Sidekiq)"]
    Lock -->|Já agendado| Done
    Enq --> Done
    HasRedis -->|Não / Erro| DbInc["increment_views_in_db (PostgreSQL direto)"]
    DbInc --> Done
```
