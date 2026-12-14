# Arquitetura do Sistema — Weby

> Gerado pelo **Arquiteto** (Reversa v1.3.6) em `2026-12-08` (re-extração consolidada)
> Nível: `completo` | Escala de confiança: 🟢 CONFIRMADO | 🟡 INFERIDO | 🔴 LACUNA

---

## 1. Visão Arquitetural Geral

O **Weby** segue uma arquitetura de **Monólito Modular Multi-Tenant (Shared Database, Shared Schema)** construído em **Ruby on Rails 8.1.4.1 / Ruby 3.3.14**, com extensão horizontal por **Rails Engines** (`vendor/engines/*`) e **Componentes de Layout** (`lib/weby/components/*`), apoiado por:

- **Servidor Web:** Puma 8 (`config/puma.rb`) atrás de proxy reverso institucional (NGINX/Apache com `X-Accel-Redirect`), com suporte opcional a TLS interno self-signed (`PUMA_SSL_ENABLED=true`).
- **Processamento Assíncrono:** Sidekiq 7.3 (`worker` container em `docker/docker-compose.yml`) consumindo filas `zip_downloads` (peso 2) e `default` sobre **Redis 7** (`GenerateAlbumZipJob`, `CleanupAlbumZipCacheJob`, `PurgeExpiredAlbumZipCachesJob` e `SyncViewsJob`), com hook `Sidekiq.configure_server` `config.on(:startup)` em `config/initializers/sidekiq.rb`.
- **Utilitários Internos de Segurança e Concorrência (`lib/weby/`):** `Weby::SafeHashSerializer` (JSON canônico + leitura AST `Ripper.sexp` sem `eval`), `Weby::SortSanitizer` (whitelist de ordenação SQL), `Weby::Current` (isolamento por thread/requisição), `Weby::ImportContext` (importação thread-safe de backups) e `Weby::ElasticQueryHelper` (kwargs Ruby 3.3 + paginação + fallback SQL).
- **Persistência Relacional:** **PostgreSQL** (`pg 1.7.0`, 37 tabelas, isolamento lógico por `site_id` + tabela de junção para compartilhamento cross-site).
- **Cache e Estado Volátil:** **Redis 7** (`:redis_cache_store` para menus/fragmentos, hashes `weby:views:*` para contagem de visualizações, locks distribuídos `SET NX` para ZIPs, expiração periódica `weby:album_zip:expired_sweep_scheduled` e agendamento de sync).
- **Object Storage:** **S3 / Ceph / MinIO** com até 3 escopos independentes de bucket (`STORAGE_*` uploads gerais, `STORAGE_*_ALBUM` fotos/ZIPs de álbuns com prefixo de cache `cache/albums/<site_id>/<album_id>/` e TTL padrão de 1 dia via `ALBUM_ZIP_CACHE_TTL_DAYS`, `STORAGE_*_ASSETS` ou `ASSETS_LOCAL=true` para assets estáticos).
- **Busca Full-Text (Opcional):** **Elasticsearch 7/8+** via **Searchkick** (`Weby::ElasticQueryHelper` com keyword arguments Ruby 3.3 e `normalize_pagination`), com fallback automático para queries SQL (`with_db_fallback`) tanto quando `ELASTICSEARCH_URL` está ausente quanto em erros de transporte/consulta (`Searchkick::Error`, `Faraday::Error`, `Timeout::Error`, `Errno::ECONNREFUSED`).
- **Rake Tasks Operacionais (`lib/tasks/`):** `weby:serialization:migrate_to_json`, `weby:albums:cleanup_stale_zips` e `weby:albums:purge_expired_zips` (`DRY_RUN=1` padrão).

---

## 2. Diagramas Relacionados

- **C4 Nível 1 (Contexto):** [c4-context.md](./c4-context.md)
- **C4 Nível 2 (Containers):** [c4-containers.md](./c4-containers.md)
- **C4 Nível 3 (Componentes):** [c4-components.md](./c4-components.md)
- **ERD Completo (37 tabelas):** [erd-complete.md](./erd-complete.md)
- **Matriz de Impacto entre Specs:** [traceability/spec-impact-matrix.md](./traceability/spec-impact-matrix.md)

---

## 3. Mapa de Integrações Externas

| Sistema Externo | Direção | Protocolo / Formato | Ponto no Código | Propósito | Confiança |
|-----------------|---------|---------------------|-----------------|-----------|-----------|
| **PostgreSQL** | Saída | TCP / SQL (`pg`) | `config/database.yml`, `ActiveRecord` | Persistência transacional de todos os sites, conteúdo e RBAC | 🟢 |
| **Redis** | Saída | RESP (`redis`/`hiredis`) | `config/initializers/{redis,sidekiq}.rb`, `ViewsSyncService`, `AlbumZipService` | Cache Rails, filas Sidekiq, buffer de views e locks distribuídos | 🟢 |
| **S3 / Ceph (Object Storage)** | Saída / Redirect | HTTPS / S3 API (`aws-sdk-s3`, `fog-aws`) | `config/environments/production.rb`, `AlbumPhoto`, `AlbumZipService`, `BackupsController` | Mídia Paperclip, cache ZIP, Presigned URLs e AssetSync | 🟢 |
| **Elasticsearch** | Saída (opcional) | HTTP / JSON (`searchkick`) | `PageElastic`, `Journal::NewsSiteElastic`, `Calendar::EventElastic` | Indexação e busca full-text avançada | 🟢 |
| **LDAP Institucional (UFG)** | Saída (opcional) | LDAP / LDAPS (`net-ldap`) | `app/controllers/sessions_controller.rb` | Autenticação corporativa e descoberta de e-mail institucional | 🟢 |
| **Shibboleth / CAFe (SSO)** | Entrada | HTTP Headers (`HTTP_SHIB_*`) + Redirect | `app/controllers/omniauth_callbacks_controller.rb`, `sessions_controller.rb` | Login federado acadêmico via token one-time em `AuthSource` | 🟢 |
| **SMTP / E-mail** | Saída | SMTP (`ActionMailer`) | `app/mailers/site_mailer.rb`, engines `feedback`/`journal`, Devise | Confirmação de cadastro, reset de senha, Fale Conosco e Newsletters | 🟢 |
| **Rollbar** | Saída (prod) | HTTPS / JSON (`rollbar`) | `config/initializers/rollbar.rb`, `ApplicationController#render_500` | Telemetria de exceções em produção | 🟢 |
| **Google Analytics** | Client-side | JS (`gtag.js` / custom) | `Site#google_analytics_code` | Métricas de audiência configuradas por portal | 🟢 |
| **Clientes da API REST v1** | Entrada | HTTPS / JSON (`weby-api-token` + `weby-app-code`) | `app/controllers/api/v1/*`, `swagger/v1/swagger.yaml` | Provisionamento automatizado de sites, páginas, menus e lookup de usuários | 🟢 |
| **GitLab CI / Registry / Webhook Deploy** | Build/Deploy | Kaniko + HTTPS Webhook | `.gitlab-ci.yml`, `sysadmin/ci-cd` | Build Zero-Trust, precompile de assets e disparo de deploy | 🟢 |

---

## 4. Registro Consolidado de Dívidas Técnicas e Riscos Arquiteturais

| ID | Severidade | Categoria | Status (2026-12-08) | Descrição e Localização | Recomendação / Resolução |
|----|------------|-----------|---------------------|-------------------------|--------------------------|
| **DT-01** | 🟢 Remediada | Segurança | Resolvida (`001`) | Uso de `eval()` em strings persistidas (`Role#permissions_hash`, `Skin#variables`, `Component#settings`, `Component.import`, views e boot de extensões) | Substituído integralmente por `Weby::SafeHashSerializer` (JSON canônico + parser AST `Ripper.sexp` retrocompatível). |
| **DT-02** | 🟢 Remediada | Segurança | Resolvida (`001`) | `ApplicationController#count_click` fazia `params[:model].titleize.constantize` sem whitelist | Restrito à whitelist estática `CLICKABLE_MODELS` (`'banner' => Sticker::Banner`) + ID numérico; retorna `400 Bad Request` para entradas inválidas. |
| **DT-03** | 🟢 Remediada | Segurança | Resolvida (`001`) | Concatenação SQL em `.order(sort_column + ' ' + sort_direction)` em `Page`, `AlbumsController`, `Journal::News`, `Calendar::Event` e 4 lixeiras | Validado via `Weby::SortSanitizer` contra whitelists explícitas por model/controller. |
| **DT-04** | 🟡 Parcial | Segurança / API | Transação atômica (`001`); `App.active` mantido (Q-03) | `API::V1::SitesController#update` agora executa validação de `managers`, troca de `local_admin` e `site.update` em `ActiveRecord::Base.transaction`; `authenticate_app` preservado sem checagem de `active` por compatibilidade | Reavaliar `active: true` e escopos após inventário dos consumidores externos da API v1. |
| **DT-05** | 🟢 Remediada | Concorrência | Resolvida (`001`) | Estado global mutável (`Import::Application::CONVAR`, `@site_domain`, `@ritems`) sob Puma multi-thread | Substituído por `Weby::ImportContext`, `request.env` e `Weby::Current` isolados por requisição/thread. |
| **DT-06** | 🟢 Remediada | Funcional / Bug | Resolvida (`001`) | Typo `mail.match` em `SessionsController#create`, senha fraca `rand(999999)` no Shibboleth, `YAML.load` e `same_date?` duplicado em `Calendar::Event` | Corrigido para `ldap_email.match?` com `Regexp.escape`, `"A#{SecureRandom.hex(32)}"`, `YAML.safe_load` restrito e definição única de `same_date?`. |
| **DT-07** | 🟡 Média | Dependências | Aberta | Permanência do Paperclip (fork git) + Sprockets 3.7.2 + `load_defaults 5.0` + 5 shims Rails 8 + dupla dependência jQuery | Planejar roadmap incremental de migração para ActiveStorage e Propshaft/jsbundling. |
| **DT-08** | 🟡 Média | Integridade BD | Aberta | 14 tabelas sem Foreign Keys no PostgreSQL (incluindo `pages`, `albums`, `album_photos`, `skins`, `components`, `auth_sources`) | Auditar registros órfãos e adicionar FKs com `validate: false` seguido de `validate_foreign_key`. |
| **DT-09** | 🟡 Baixa | Manutenibilidade | Aberta | Código morto/duplicado (`acadufg` comentado, `views` sem escrita ativa, `#TODO move this block` repetido nos 5 `engine.rb`) | Confirmar status via `questions.md` e consolidar base comum de engines. |
