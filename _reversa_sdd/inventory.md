# Inventário do Projeto — Weby

> Gerado pelo **Scout** (Reversa v1.3.6) em `2026-12-08` (re-extração consolidada)
> Nível de documentação: `completo` | Raiz: `/home/marcos/Projetos/weby`

---

## 1. Visão Geral

O **Weby** é um CMS (Content Management System) multi-site desenvolvido em **Ruby on Rails 8.1.4.1** com **Ruby 3.3.14**, mantido pela equipe do Cercomp/UFG para hospedar múltiplos portais institucionais (domínios e subdomínios) a partir de uma única base de código e banco PostgreSQL. O sistema combina um núcleo Rails monolítico (`app/`, `lib/weby/`) com cinco **Rails Engines** de extensão montados dinamicamente em `vendor/engines/` (`journal`, `calendar`, `feedback`, `sticker`, `acadufg`), processamento assíncrono via **Sidekiq + Redis**, busca full-text com **Searchkick / Elasticsearch**, armazenamento de mídia/assets em **S3 (Ceph/AWS)** ou local, e uma API REST v1 documentada via **Rswag / OpenAPI**.

---

## 2. Estrutura de Pastas

```text
weby/
├── app/
│   ├── assets/               # Imagens (30), JS (26), SCSS (7), fontes
│   ├── controllers/
│   │   ├── admin/            # Administração global (10 controllers)
│   │   ├── api/v1/           # API REST v1 (10 controllers)
│   │   ├── concerns/         # Mixins de controllers (2)
│   │   ├── sites/            # Front-end público dos sites (5 controllers)
│   │   │   └── admin/        # Administração local de cada site (17 controllers + menus/)
│   │   └── *.rb              # Devise/OmniAuth, Profiles, Notifications, Captcha (9)
│   ├── helpers/              # Helpers de view (19)
│   ├── inputs/               # Custom inputs SimpleForm (2)
│   ├── jobs/                 # ActiveJob / Sidekiq (GenerateAlbumZipJob, CleanupAlbumZipCacheJob, PurgeExpiredAlbumZipCachesJob, SyncViewsJob)
│   ├── mailers/              # SiteMailer (1)
│   ├── models/               # 25 models + 6 concerns
│   ├── serializers/          # ActiveModel::Serializers (4)
│   └── views/                # ERB templates (admin, sites, devise, layouts, errors, etc.)
├── bin/                      # Executáveis Rails/Bundler/Puma/Sidekiq (8)
├── config/
│   ├── breadcrumbs/          # Definições Gretel (15)
│   ├── environments/         # development, test, production
│   ├── initializers/         # 29 initializers (Devise, Paperclip, Redis, Sidekiq, Searchkick, etc.)
│   ├── locales/              # I18n pt-BR/en/es (11 + subpastas)
│   ├── application.rb        # Configuração central Rails (load_defaults 5.0, TZ Brasilia)
│   ├── routes.rb             # Roteamento central multi-tenant (Subdomain / GlobalDomain / Engines)
│   ├── database.yml          # PostgreSQL
│   ├── puma.rb / sidekiq.yml # Servidores web e worker
│   └── storage.yml           # Configuração de storage
├── db/
│   ├── schema.rb             # Schema consolidado PostgreSQL
│   ├── seeds.rb              # Dados iniciais (roles, settings, locales, site/admin seed)
│   ├── migrate/              # 57 migrations do core
│   └── data_migrations/      # 16 scripts de migração de dados
├── docker/                   # Dockerfile (multi-stage), Dockerfile-gitlab, docker-compose.yml, entrypoint.sh
├── e2e/                      # Testes E2E Playwright (10 specs, fixtures, support)
├── lib/
│   ├── assets/               # Assets compartilhados (JS/SCSS)
│   ├── generators/           # Gerador de componentes Weby
│   ├── paperclip_processors/ # Processador customizado de imagem/crop
│   ├── tasks/                # Rake tasks (4: serialization, cleanup/purge album zips, etc.)
│   └── weby/                 # Núcleo arquitetural (21 módulos .rb + subpastas)
│       ├── components/       # 16 componentes reutilizáveis de layout
│       ├── themes/           # 9 temas institucionais (ufg, ufg2, portal, jornal, etc.)
│       ├── config/           # Configurações internas (4)
│       ├── content_i18n/     # Suporte a conteúdo multilíngue (3)
│       └── *.rb              # Multisites, Subdomain, GlobalDomain, Current, ImportContext, SafeHashSerializer, SortSanitizer, ElasticQueryHelper, Rights, Cache, Assets, AlbumZipService, ViewsSyncService
├── rancher/                  # Manifestos legados de deploy (develop, master)
├── scripts/dev/              # Scripts de bootstrap de ambiente local
├── spec/                     # 92 arquivos RSpec (controllers, models, requests, jobs, lib, helpers)
├── swagger/v1/               # Especificação OpenAPI gerada pelo Rswag
└── vendor/
    ├── engines/              # 5 Rails Engines de domínio
    │   ├── acadufg/          # Integração acadêmica UFG (1 migration)
    │   ├── calendar/         # Eventos e calendário (5 migrations)
    │   ├── feedback/         # Formulários de contato/fale conosco (3 migrations)
    │   ├── journal/          # Notícias e newsletters (2 migrations)
    │   └── sticker/          # Banners e destaques (6 migrations)
    ├── gems/                 # Gems vendored localmente (rails-assets-jquery/select2/tinymce)
    └── assets/               # Assets estáticos de terceiros
```

> Exclusões da contagem de código-fonte: `node_modules/`, `.git/`, `.reversa/`, `_reversa_sdd/`, `.agents/`, `tmp/`, `log/`, `public/up/`, `vendor/gems/`, `vendor/assets/`, `playwright-report/`, `test-results/`.

---

## 3. Linguagens e Distribuição de Arquivos

Total de arquivos de código-fonte/configuração/assets versionados (incluindo `vendor/engines/`): **3.037 arquivos**.

| Linguagem / Tipo | Extensões | Quantidade | Papel Principal |
|------------------|-----------|------------|-----------------|
| **Ruby** | `.rb`, `.rake`, `.gemspec` | 585 | Backend Rails, Engines, Jobs, Services, Specs |
| **YAML** | `.yml`, `.yaml` | 423 | I18n locales, configurações, CI/CD, Docker Compose, OpenAPI |
| **ERB / HTML** | `.erb`, `.html` | 384 | Views server-side, templates de componentes e temas |
| **SCSS / CSS** | `.scss`, `.css` | 174 | Estilos de temas, painel admin, componentes e galeria |
| **JavaScript** | `.js` | 92 | Interatividade jQuery/Bootstrap/TinyMCE, Lightbox, testes Playwright E2E |
| **Imagens / Fontes** | `.png`, `.svg`, `.jpg`, `.gif`, `.ico`, `.eot`, `.ttf`, `.woff` | 1.270+ | Ícones, assets de temas e bandeiras de idioma |
| **Shell / Templates / Docs** | `.sh`, `.tt`, `.md` | 13 | Entrypoints, geradores Thor/Rails, documentação |

**Linguagem primária:** Ruby (`3.3.14p208`).

---

## 4. Pontos de Entrada, Configuração e CI/CD

### Pontos de Entrada
- `config.ru` — Rack entry point
- `config/application.rb` — Boot da aplicação Rails (`Weby::Application`, `load_defaults 5.0`, `time_zone = 'Brasilia'`, `default_locale = 'pt-BR'`)
- `config/routes.rb` — Roteamento centralizado com constraints `Weby::Subdomain` (portais), `Weby::GlobalDomain` (admin global e API v1) e montagem dinâmica de `Weby.extensions`
- `bin/rails`, `bin/puma`, `bin/rake` — CLI e servidor web
- `docker/entrypoint.sh` — Entrypoint de container (suporta geração automática de certificado SSL self-signed para Puma com lock de arquivo)
- `config/sidekiq.yml` — Worker Sidekiq com filas `zip_downloads` (peso 2) e `default`

### Arquivos de Configuração Chave
- `Gemfile` / `Gemfile.lock` (Bundler `2.4.20`) e `package.json` / `package-lock.json` (npm)
- `config/database.yml`, `config/puma.rb`, `config/storage.yml`, `config/cable.yml`, `config/secrets.yml`
- `config/initializers/*.rb` (29 arquivos: `devise.rb`, `paperclip.rb`, `redis.rb`, `sidekiq.rb`, `searchkick.rb`, `assets.rb`, `weby.rb`, `rollbar.rb`, `rswag_*.rb`, `session_store.rb`, etc.)
- `.env.dev.example` e `docker/.env.example` (templates de variáveis de ambiente — credenciais de produção não são lidas conforme política de segurança)
- `playwright.config.js` e `Makefile`

### Infraestrutura e CI/CD
- **GitLab CI (`.gitlab-ci.yml`):** pipeline de 3 estágios (`build` -> `precompile` -> `deploy`) para branches `master` e `develop`:
  1. `base`: build multi-stage da imagem base via **Kaniko** (`docker/Dockerfile`)
  2. `precompile`: `rake assets:precompile` + `assets:clean` (com suporte a `ASSETS_LOCAL=true` para manter `public/assets` na imagem sem enviar ao bucket S3 de produção, ou `AssetSync` quando `false`)
  3. `attach-assets`: empacota `public/assets/` na imagem final via Kaniko (`docker/Dockerfile-gitlab`)
  4. `deploy`: template externo incluído de `sysadmin/ci-cd` (`/templates/deploy-webhook.yml`)
- **CI legado:** `.travis.yml`, `.hound.yml`, `.pullreview.yml`, `rancher/`
- **Docker:** `docker/docker-compose.yml` (produção/homologação: `redis:7-alpine`, `weby` Puma, `worker` Sidekiq) e `docker-compose.dev.yml` + `Dockerfile.dev` (desenvolvimento: `postgres:17-alpine`, `weby`)

---

## 5. Banco de Dados (Visão Superficial)

- **SGBD:** PostgreSQL (`pg 1.7.0`, dev em `postgres:17-alpine`)
- **Schema consolidado:** `db/schema.rb`
- **Seeds:** `db/seeds.rb`
- **Migrations do Core:** 57 arquivos em `db/migrate/` + 16 scripts em `db/data_migrations/`
- **Migrations dos Engines:** 17 arquivos (`acadufg`: 1, `calendar`: 5, `feedback`: 3, `journal`: 2, `sticker`: 6)
- **Models:** 25 models no core (`app/models/`) + 6 concerns + models em cada uma das 5 engines em `vendor/engines/`

---

## 6. Cobertura de Testes

| Suite | Framework | Quantidade | Distribuição |
|-------|-----------|------------|--------------|
| **Unitários / Integração / Request** | RSpec (`rspec-rails 8.1.0`), `factory_bot_rails`, `shoulda-matchers`, `rswag-specs`, `capybara` | **92 arquivos** | Cobertura expandida com specs de `SafeHashSerializer`, `SortSanitizer`, `ImportContext`, `Subdomain`, `ElasticQueryHelper`, `AlbumZipService`, `CleanupAlbumZipCacheJob`, `PurgeExpiredAlbumZipCachesJob`, API v1, LDAP/Shibboleth e `Calendar::Event` |
| **End-to-End (E2E)** | Playwright (`@playwright/test ~1.60.0`) | **10 arquivos** | `01_authentication` até `10_activity_records_and_news_scheduling` (execução sequencial, `workers: 1`) |

---

## 7. Módulos Identificados para Escavação (Fase 2)

| # | Módulo | Escopo Principal |
|---|--------|------------------|
| 1 | `multisite_core` | Multi-tenancy (`Site`, `Subdomain`, `GlobalDomain`), `Grouping`, `Locale`, `Setting`, `App`, `Skin`/`Style`/Themes, `Backup`, `Statistics`, `ActivityRecord`, `View`/`ViewsSyncService`, `Notification` |
| 2 | `auth_rbac` | Autenticação (`User`, Devise 5, LDAP via `net-ldap`, OmniAuth Shibboleth, `AuthSource`, `UserLoginHistory`, `SimpleCaptcha`) e Autorização (`Role`, `Weby::Rights`, `Profiles`) |
| 3 | `cms_pages_menus` | Gestão de conteúdo core (`Page`, `Menu`, `MenuItem`, `Repository`, `PostsRepository`, `ContentI18n`), busca (`Searchkick`/`Elasticsearch`, `ElasticQueryHelper`), sistema de `Component` (`lib/weby/components/*`) e `Theme` (`lib/weby/themes/*`) |
| 4 | `albums_gallery` | Galeria fotográfica (`Album`, `AlbumPhoto`, `AlbumTag`), ZIP assíncrono (`AlbumZipService`, `GenerateAlbumZipJob`), views de foto via Redis (`SyncViewsJob`), Paperclip S3/local e front-end Masonry/Lightbox |
| 5 | `api_v1` | API REST v1 (`app/controllers/api/v1/*`), autenticação de `App`/tokens, `app/serializers/*` e documentação OpenAPI (`swagger/v1/`, `rswag`) |
| 6 | `extensions_engines` | Arquitetura de extensões (`Extension`, `Weby::Extension`) e os 5 Rails Engines em `vendor/engines/` (`journal`, `calendar`, `feedback`, `sticker`, `acadufg`) |
| 7 | `infra_assets_pipeline` | Configuração Rails/initializers, pipeline de assets (`Sprockets`, `AssetSync`, `ASSETS_LOCAL`, `STORAGE_*_ASSETS`), cache Redis, Sidekiq, Docker/Compose e GitLab CI (Kaniko) |

---

## 8. Sugestão de Organização das Specs

- **Granularidade sugerida:** `hybrid` (módulo na raiz, casos de uso / componentes aninhados)
- **Justificativa:** O Weby combina múltiplos sinais estruturais de peso equivalente: roteamento centralizado multi-tenant (`config/routes.rb` + API v1), módulos de domínio bem definidos (core + 5 Rails Engines em `vendor/engines/` + 16 componentes em `lib/weby/components/`) e suíte E2E orientada a fluxos de negócio (`e2e/specs/`).
