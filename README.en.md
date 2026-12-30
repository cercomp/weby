<div align="center">

<img src="https://files.cercomp.ufg.br/weby/up/350/o/weby-logo.png" alt="Weby CMS" width="220" />

# Weby CMS

**Open source multisite and multidomain content management platform.**

Developed by [Cercomp / UFG](https://www.cercomp.ufg.br) (Federal University of Goiás) to manage institutional portals, pages, news, events, and file repositories in a simple, flexible, and extensible way.

<p>
  <a href="README.md"><strong>🇧🇷 Leia em Português</strong></a>
</p>

<p>
  <img src="https://img.shields.io/badge/Ruby-3.3.14-CC342D?style=flat-square&logo=ruby&logoColor=white" alt="Ruby 3.3.14" />
  <img src="https://img.shields.io/badge/Rails-8.1.4.1-D30001?style=flat-square&logo=rubyonrails&logoColor=white" alt="Rails 8.1.4.1" />
  <img src="https://img.shields.io/badge/PostgreSQL-13+-4169E1?style=flat-square&logo=postgresql&logoColor=white" alt="PostgreSQL" />
  <img src="https://img.shields.io/badge/Redis-7-DC382D?style=flat-square&logo=redis&logoColor=white" alt="Redis 7" />
  <img src="https://img.shields.io/badge/Docker-Compose-2496ED?style=flat-square&logo=docker&logoColor=white" alt="Docker" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--2.0-blue?style=flat-square" alt="License GPL-2.0" /></a>
</p>

<p>
  <a href="#about">About</a> •
  <a href="#screenshots">Screenshots</a> •
  <a href="#key-features">Features</a> •
  <a href="#architecture-and-stack">Architecture</a> •
  <a href="#running-locally">Quickstart</a> •
  <a href="#cicd-and-docker">CI/CD & Docker</a> •
  <a href="#tests">Tests</a> •
  <a href="#documentation">Documentation</a> •
  <a href="#contributing">Contributing</a>
</p>

</div>

---

## About

**Weby** lets you manage multiple websites and domains from a single installation, providing real-time content creation and publishing with no coding required.

Its three core design pillars are:

- **Simple:** an intuitive, interactive interface for editors and first-time users.
- **Flexible:** advanced layout, styling, and permission options for experienced teams.
- **Extensible:** a modular architecture built on Rails engines under `vendor/engines/*`, allowing new capabilities to be linked to the core.

> Explore live portals built with Weby at **[portais.ufg.br](https://portais.ufg.br)**.

---

## Screenshots

<sub>Click any thumbnail to open the full-size image.</sub>

<table>
  <tr>
    <td align="center">
      <a href="docs/images/portal.png"><img src="docs/images/portal.png" alt="Weby Portal" width="140" /></a><br />
      <sub><strong>Published portal</strong></sub>
    </td>
    <td align="center">
      <a href="docs/images/painel_admin.png"><img src="docs/images/painel_admin.png" alt="Admin Panel" width="140" /></a><br />
      <sub><strong>Admin panel</strong></sub>
    </td>
    <td align="center">
      <a href="docs/images/calendario.png"><img src="docs/images/calendario.png" alt="Event Calendar" width="140" /></a><br />
      <sub><strong>Event calendar</strong></sub>
    </td>
  </tr>
</table>

---

## Key Features

### Content & Portal Management
- **Multisite and Multidomain:** manage several independent portals from a single instance.
- **Dynamic pages, menus, and layouts:** configurable visual structure with reusable components and custom styles.
- **Internationalization (i18n):** multi-language support (default `pt-BR`).
- **Built-in Help Center (`/help`):** user guides served directly by the application (alias `/ajuda`).
- **Backup and restore (`/admin/backups`):** site backup generation and import directly from the admin panel.

### Media, Sharing & Engagement
- **File repositories and albums:** S3/Ceph-compatible storage with asynchronous ZIP generation via Sidekiq and direct downloads through presigned URLs.
- **Native URL shortener:** short links at `/r/:code` with an admin dashboard at `/admin/short_urls`.
- **RSS/Atom feed (`/feed`):** publishing with HTTP/Redis caching.
- **Integrated search:** Elasticsearch indexing (`searchkick`) with automatic database fallback.
- **Social media integration (`admin/edit` → Social Media):** configuration of sharing links on Twitter, Facebook, and WhatsApp.

### Security & Access Control
- **Flexible users, roles, and permissions:** authentication via Devise, LDAP, and Shibboleth (OmniAuth).
- **Bot and abuse protection:** validation on public forms, SQL sorting sanitization, and crawler blocking on heavy endpoints.
- **Error monitoring and diagnostics (`/admin/error_logs`):** internal 500 errors generate a unique code correlated with `request_id`, structured JSON logging to `stdout` (`[WEBY_500]`), and admin-only lookup in the dashboard.
- **Media governance (`/admin/media_governance`):** per-site storage usage tracking, expired trash cleanup (with `dry-run` mode), Shrine backfill trigger, and direct links to each site's portal, file repository, and albums.

### Extensions & Modules (`vendor/engines/*` and core)
- **News** (`vendor/engines/journal`) — news and editorial publishing.
- **Events** (`vendor/engines/calendar`) — event calendar with date-range filtering and Google Calendar export.
- **Banners** (`vendor/engines/sticker`) — banners, highlights, and promotional elements.
- **Photo Gallery** (`core` — albums) — photo albums with covers, tags, and asynchronous ZIP downloads.
- **Contact Us** (`vendor/engines/feedback`) — user suggestions and feedback collection.

---

## Architecture and Stack

```mermaid
flowchart LR
    U["Browser / WebyUploader"] -->|"1. Presign / Complete (JSON)"| W["Weby - Rails 8.1 + Puma 8"]
    U -->|"2. Direct PUT (0 bytes on Puma)"| S3[("S3 / Ceph Storage")]
    W --> PG[("PostgreSQL")]
    W --> R[("Redis 7")]
    W --> ES[("Elasticsearch / Searchkick")]
    R --> SK["Sidekiq Worker (media_processing / zip_downloads)"]
    SK --> V["libvips42 (WebP + Thumbs) / marcel / ClamAV opt."]
    SK --> PG
    SK --> S3
```

| Layer | Technology |
| :--- | :--- |
| **Language & Framework** | Ruby `3.3.14` · Rails `8.1.4.1` |
| **Server & Background Jobs** | Puma `8.x` · Sidekiq `7.3` (`media_processing`, `zip_downloads` queues) |
| **Database & Cache** | PostgreSQL · Redis `7` |
| **Search** | Elasticsearch · Searchkick `4.3` |
| **Storage & Media** | S3 / Ceph (`Weby::StorageClient` + `aws-sdk-s3` + `shrine ~> 3.6` dual-read + legacy `paperclip`) · `libvips42` (WebP) · `marcel` |
| **API Docs** | OpenAPI / Swagger (`rswag`) |
| **Testing** | RSpec `8.x` · Shoulda Matchers · Playwright |
| **Authentication** | Devise · OmniAuth Shibboleth · LDAP |

---

## Running Locally

### Prerequisites
- [Docker](https://www.docker.com/) and Docker Compose

### Step by step

1. **Clone the repository:**
   ```bash
   git clone https://github.com/cercomp/weby.git
   cd weby
   ```

2. **Configure environment variables:**
   Ensure a local `.env` file matching `docker-compose.yml` is present (never use production credentials).

3. **Start the development environment:**
   ```bash
   docker compose up --build
   ```
   The application will be available at `http://localhost:3000` with:
   - `weby_app` (Rails server on port `3000`)
   - `weby_worker` (Sidekiq)
   - `weby_db` (PostgreSQL 13 on port `5432`)
   - `weby_redis` (Redis 7 on port `6379`)

4. **Prepare the database** (in another terminal, on first run):
   ```bash
   docker compose exec weby bundle exec rails db:prepare db:seed
   ```

---

## CI/CD and Docker

### Official Docker file layout

| Path | Purpose |
| :--- | :--- |
| `docker-compose.yml` (root) | Local development (`weby_app`, `weby_worker`, `weby_db`, `weby_redis`) |
| `docker/Dockerfile.dev` | Local development image (with gem caching) |
| `docker/Dockerfile` | Production/CI base build (uses `OS_BUILDER_IMAGE` / `OS_RUNTIME_IMAGE` + non-root `10001:10001` runtime) |
| `docker/Dockerfile.os-builder` | OS base image with Debian build packages and `bundler 2.4.20` |
| `docker/Dockerfile.os-runtime` | OS base runtime image (libs, `TZ`, `MALLOC_ARENA_MAX`, `weby` user) |
| `docker/build-os-base.sh` | Helper script to build, export, or push the OS base images |
| `docker/Dockerfile-gitlab` | Packages precompiled assets on top of the intermediate `:${CI_COMMIT_SHORT_SHA}-base` tag |
| `docker/docker-compose.yml` | Official production compose file (used by CI/CD) |
| `docker/entrypoint.sh` | Startup script and optional internal SSL bootstrap |

- **CI/CD pipeline documentation (didactic PDF, pt-BR):** [relatorio_otimizacao_cicd_weby.pdf](docs/relatorio_otimizacao_cicd_weby.pdf)
- **Technical plan:** [ci-cd-optimization-plan.md](docs/ci-cd-optimization-plan.md)
- **OS base images & rollback:** [os-base-images.md](docs/os-base-images.md)

---

## Tests

Run isolated unit specs without database or external network access:

```bash
docker run --rm --network none \
  -v "$(pwd)":/opt/weby \
  -v weby_bundle_cache:/usr/local/bundle \
  -w /opt/weby weby_weby:latest \
  bundle exec rspec --options /dev/null --require spec_helper --format documentation spec/lib/weby/<file>_spec.rb
```

Validate the production compose configuration:

```bash
docker compose --project-directory . -f docker/docker-compose.yml config
```

---

## VS Code Debugging (Optional)

Add to `.vscode/launch.json`:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Rails server",
      "type": "Ruby",
      "request": "launch",
      "program": "${workspaceFolder}/bin/rails",
      "args": ["server", "-p", "3000", "-b", "lvh.me"]
    }
  ]
}
```

---

## Documentation

- **Change report `develop` vs `master` (Markdown, pt-BR):** [docs/relatorio-mudancas-develop-vs-master.md](docs/relatorio-mudancas-develop-vs-master.md) — living concise report of features exclusive to `develop` (94 commits / 70 non-merge), pending migrations, and merge checklist.
- **Change report `develop` vs `master` (PDF, pt-BR):** [docs/relatorio-mudancas-develop-vs-master.pdf](docs/relatorio-mudancas-develop-vs-master.pdf) — executive 2-page A4 PDF tracked until merging into `master`.
- **APIs & Endpoints documentation (Markdown, pt-BR):** [docs/documentacao-api-weby.md](docs/documentacao-api-weby.md) — living guide covering REST v1, OpenAPI/Swagger, URL shortener `/r/*`, direct S3 uploads, and internal/engine routes.
- **APIs & Endpoints documentation (PDF, pt-BR):** [docs/documentacao-api-weby.pdf](docs/documentacao-api-weby.pdf) — executive 4-page A4 PDF with the Direct-to-S3 diagram and full catalog.
- **Weby CMS Brand Manual (Markdown, pt-BR):** [docs/manual-da-marca-weby.md](docs/manual-da-marca-weby.md) — concept, SVG catalog, official palette (`#0067AC` + `#0B2D4D`), and usage guidelines.
- **Weby CMS Brand Manual (PDF, pt-BR):** [docs/manual-da-marca-weby.pdf](docs/manual-da-marca-weby.pdf) — executive 2-page A4 PDF ready for sharing.
- **Updated architecture & uploads overview (Markdown, pt-BR):** [docs/arquitetura-atualizada_uploads.md](docs/arquitetura-atualizada_uploads.md) — consolidated stack, gains (e.g. `-35% to -55%` average public image weight with WebP), and `/admin` highlights.
- **Updated architecture & uploads overview (PDF, pt-BR):** [docs/arquitetura-atualizada_uploads.pdf](docs/arquitetura-atualizada_uploads.pdf) — executive 2-page A4 PDF with the updated architecture diagram.
- **Upload system modernization report (PDF, pt-BR):** [docs/relatorio_modernizacao_uploads_weby.pdf](docs/relatorio_modernizacao_uploads_weby.pdf) — technical diagnosis, Phases 0–3, and KPIs.
- **Rollout guide (Shrine / libvips, pt-BR):** [docs/guia-rollout-uploads.md](docs/guia-rollout-uploads.md) — migrate, backfill, S3 CORS, and trash retention policy.
- **CI/CD pipeline optimization report (PDF, pt-BR):** [docs/relatorio_otimizacao_cicd_weby.pdf](docs/relatorio_otimizacao_cicd_weby.pdf) · [technical plan](docs/ci-cd-optimization-plan.md) · [OS base images](docs/os-base-images.md).
- **Technical specification & addenda:** [_reversa_sdd/](_reversa_sdd/) directory (see addendum [008-modernizacao-admin-temas-painel-global-e-albuns.md](_reversa_sdd/addenda/008-modernizacao-admin-temas-painel-global-e-albuns.md) — themes, dark mode, global `/admin` dashboard, media governance, albums, and AJAX pagination).
- **Built-in Help Center:** `/help` route (source in [config/help_center/guides.yml](config/help_center/guides.yml)).
- **README (PDF):** [docs/README.pdf](docs/README.pdf).
- **Project website:** [github.com/cercomp/weby](https://github.com/cercomp/weby)
- **Wiki:** [github.com/cercomp/weby/wiki](https://github.com/cercomp/weby/wiki)

---

## Contributing

1. Create a branch from the main branch.
2. Follow **Conventional Commits** (`feat(scope): ...`, `fix(scope): ...`, `docs(scope): ...`).
3. Include RSpec tests for new features or bug fixes.
4. When changing user-facing features, update `config/help_center/guides.yml`.
5. Open a Pull Request describing the context and how to verify the change.

---

## Authors and License

- **Authors and collaborators:** [Collaborators list](https://weby.cercomp.ufg.br/pages/67630-collaborators?locale=en) · Developed by Cercomp / UFG.
- **License:** Free Software released under the **[GPL-2.0](LICENSE)** license.
