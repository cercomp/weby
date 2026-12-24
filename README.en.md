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
      <a href="docs/images/portal.png"><img src="docs/images/portal.png" alt="Weby Portal" width="240" /></a><br />
      <sub><strong>Published portal</strong></sub>
    </td>
    <td align="center">
      <a href="docs/images/painel_admin.png"><img src="docs/images/painel_admin.png" alt="Admin Panel" width="240" /></a><br />
      <sub><strong>Admin panel</strong></sub>
    </td>
    <td align="center">
      <a href="docs/images/calendario.png"><img src="docs/images/calendario.png" alt="Event Calendar" width="240" /></a><br />
      <sub><strong>Event calendar</strong></sub>
    </td>
  </tr>
</table>

**New — Internal Error Diagnostics (`/admin/error_logs`):**

![500 Error diagnostics and Error Logs admin panel](docs/images/logs_erro.svg)

---

## Key Features

### Content & Portal Management
- **Multisite and Multidomain:** manage several independent portals from a single instance.
- **Dynamic pages, menus, and layouts:** configurable visual structure with reusable components and custom styles.
- **Internationalization (i18n):** multi-language support (default `pt-BR`).
- **Built-in Help Center (`/help`):** user guides served directly by the application (alias `/ajuda`).
- **Integrated Error Logs (`/admin/error_logs`):** internal 500 errors generate a unique code correlated with `request_id` (`YYMMDD-XXXXXXXX`), with a **Copy** button, structured JSON logging to `stdout` (`[WEBY_500]`), and direct lookup in the admin panel (with old-record pruning).

### Media, Sharing & Engagement
- **File repositories and albums:** S3/Ceph-compatible storage with asynchronous ZIP generation via Sidekiq and direct downloads through presigned URLs.
- **Native URL shortener:** short links at `/r/:code` with an admin dashboard at `/admin/short_urls`.
- **RSS/Atom feed (`/feed`):** publishing with HTTP/Redis caching.
- **Integrated search:** Elasticsearch indexing (`searchkick`) with automatic database fallback.

### Security & Access Control
- **Flexible users, roles, and permissions:** authentication via Devise, LDAP, and Shibboleth (OmniAuth).
- **Bot and abuse protection:** validation on public forms, SQL sorting sanitization, and crawler blocking on heavy endpoints.

### Modular Engines (`vendor/engines/*`)
- **Journal** — news and editorial publishing.
- **Calendar** — event calendar with date-range filtering and Google Calendar export.
- **Feedback** — user suggestions and feedback collection.
- **Sticker** — banners, highlights, and promotional elements.

---

## Architecture and Stack

```mermaid
flowchart LR
    U[Browser / Client] --> W[Weby - Rails 8.1 + Puma 8]
    W --> PG[(PostgreSQL)]
    W --> R[(Redis 7)]
    W --> ES[(Elasticsearch / Searchkick)]
    W --> S3[(S3 / Ceph Storage)]
    R --> SK[Sidekiq Worker]
    SK --> PG
    SK --> S3
```

| Layer | Technology |
| :--- | :--- |
| **Language & Framework** | Ruby `3.3.14` · Rails `8.1.4.1` |
| **Server & Background Jobs** | Puma `8.x` · Sidekiq `7.3` |
| **Database & Cache** | PostgreSQL · Redis `7` |
| **Search** | Elasticsearch · Searchkick `4.3` |
| **Storage** | S3 / Ceph (`paperclip` + `aws-sdk-s3`) |
| **API Docs** | OpenAPI / Swagger (`rswag`) |
| **Testing** | RSpec `8.x` · Shoulda Matchers |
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
| `docker/Dockerfile` | Production/CI base build (slim `base` stage + non-root `10001:10001` runtime) |
| `docker/Dockerfile-gitlab` | Packages precompiled assets on top of the intermediate `:${CI_COMMIT_SHORT_SHA}-base` tag |
| `docker/docker-compose.yml` | Official production compose file (used by CI/CD) |
| `docker/entrypoint.sh` | Startup script and optional internal SSL bootstrap |

> Legacy/duplicate files `Dockerfile.dev` (root), `docker-compose.dev.yml` (root), and `docker/Dockerfile-precompile` were removed to keep a single official structure.

### GitLab CI Pipeline (Kaniko)

`.gitlab-ci.yml` runs three chained stages without Docker-in-Docker:

1. **`base` (Kaniko):** uses `--cache-repo` (`--cache-ttl=168h`) and isolates `Gemfile`, `Gemfile.lock`, `vendor/gems/`, and engine specs before `bundle install`, pushing the intermediate `:${CI_COMMIT_SHORT_SHA}-base` tag.
2. **`precompile`:** runs on `:${CI_COMMIT_SHORT_SHA}-base`, caches `tmp/cache/assets` (keyed by `Gemfile.lock` + `config/initializers/assets.rb`), and skips redundant `assets:clean` when `ASSETS_LOCAL != true`.
3. **`attach-assets` (Kaniko):** pushes `:latest` and `:${CI_COMMIT_SHORT_SHA}` **once**, only after assets are attached.
4. **Smart triggers (`rules: changes:`):** docs-only commits (`README*.md`, `docs/**`, `spec/**`, `LICENSE`) skip the full build.

- **Full didactic report (PDF, pt-BR):** [relatorio_otimizacao_cicd_weby.pdf](docs/relatorio_otimizacao_cicd_weby.pdf)
- **Technical plan:** [ci-cd-optimization-plan.md](docs/ci-cd-optimization-plan.md)
- **Measured cold-run baseline (1st GitLab run):** `21m34s` (populating initial caches); subsequent warm-cache runs are estimated at `~2–4 min` for typical code commits.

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

- **Technical specification:** `_reversa_sdd/` directory
- **Built-in Help Center:** `/help` route (source in `config/help_center/guides.yml`)
- **Project website:** [weby.cercomp.ufg.br](https://weby.cercomp.ufg.br)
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
