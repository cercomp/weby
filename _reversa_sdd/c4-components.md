# Diagrama C4 — Nível 3: Componentes (Container Web & Worker) — Weby

> Gerado pelo **Arquiteto** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

```mermaid
flowchart LR
    subgraph Routing["Camada de Roteamento e Contexto"]
        Router["config/routes.rb (Subdomain / GlobalDomain / Extension constraints)"]
        AppCtrl["ApplicationController (current_site, RBAC, locale, count_view, record_activity)"]
    end

    subgraph AuthMod["Auth & RBAC"]
        AuthCtrls["Sessions / Omniauth / Registrations / Profiles Controllers"]
        Rights["Weby::Rights + Role + User + AuthSource"]
    end

    subgraph CoreCMS["CMS Core & Multi-Site"]
        SiteAdmin["Admin Global + Sites::Admin Controllers"]
        CmsModels["Site, Skin, Style, Component, Page, Menu, MenuItem, Repository"]
        CompEngine["Motor de Componentes (16 core + 8 engines) e 9 Temas"]
        I18nLib["Weby::ContentI18n + Trashable + HasSlug"]
    end

    subgraph GalleryMod["Galeria e Assíncrono"]
        AlbCtrls["Sites::AlbumsController + Sites::AlbumPhotosController"]
        ZipSvc["Weby::AlbumZipService + GenerateAlbumZipJob"]
        ViewsSvc["Weby::ViewsSyncService + SyncViewsJob"]
    end

    subgraph ApiMod["API REST v1"]
        ApiV1["API::V1::* Controllers (10) + Serializers + Rswag"]
    end

    subgraph Engines["Rails Engines (vendor/engines)"]
        Journal["journal (News, NewsSite, Newsletter)"]
        Calendar["calendar (Event, EventSite)"]
        Sticker["sticker (Banner, BannerSite)"]
        Feedback["feedback (Group, Message)"]
    end

    Router --> AppCtrl
    Router --> ApiV1
    AppCtrl --> AuthCtrls
    AppCtrl --> SiteAdmin
    AppCtrl --> AlbCtrls
    AppCtrl --> Journal
    AppCtrl --> Calendar
    AppCtrl --> Sticker
    AppCtrl --> Feedback

    AuthCtrls --> Rights
    SiteAdmin --> CmsModels
    CmsModels --> I18nLib
    CmsModels --> CompEngine
    AlbCtrls --> ZipSvc
    AlbCtrls --> ViewsSvc
    AppCtrl --> ViewsSvc
    ApiV1 --> CmsModels
    ApiV1 --> Rights
```
