# Dependências do Projeto — Weby

> Gerado pelo **Scout** (Reversa v1.3.6) em `2026-12-05`
> Fontes: `Gemfile`, `Gemfile.lock`, `package.json`, `docker/Dockerfile`

---

## 1. Runtime e Gerenciadores de Pacotes

| Componente | Versão | Fonte |
|------------|--------|-------|
| **Ruby** | `3.3.14` (`3.3.14p208`) | `Gemfile`, `Gemfile.lock`, `docker/Dockerfile` |
| **Bundler** | `2.4.20` | `Gemfile.lock`, `docker/Dockerfile` |
| **Node.js / npm** | Instalado no container e host (Playwright) | `package.json`, `docker/Dockerfile` |
| **PostgreSQL** | `17-alpine` (dev) / `pg 1.7.0` | `docker-compose.dev.yml`, `Gemfile.lock` |
| **Redis** | `7-alpine` (compose) / `redis 4.8.1` | `docker/docker-compose.yml`, `Gemfile.lock` |

---

## 2. Dependências Ruby (Core / Produção)

| Gem | Constraint (`Gemfile`) | Resolvida (`Gemfile.lock`) | Finalidade |
|-----|------------------------|----------------------------|------------|
| `rails` | `= 8.1.4.1` | `8.1.4.1` | Framework web MVC / ActiveRecord / ActiveJob |
| `puma` | `~> 8.0, >= 8.0.2` | `8.1.4` | Servidor HTTP/HTTPS de produção |
| `thin` | `~> 1.7.2` | — | Servidor alternativo legado declarado no Gemfile |
| `pg` | `~> 1.5` | `1.7.0` | Driver PostgreSQL |
| `sidekiq` | `~> 7.3` | `7.3.10` | Processamento assíncrono de jobs (`GenerateAlbumZipJob`, `SyncViewsJob`) |
| `redis` | `~> 4.2` | `4.8.1` | Cliente Redis (cache, Sidekiq, contadores de views, lock/status ZIP) |
| `hiredis` | `~> 0.6.3` | `0.6.3` | Driver C para Redis |
| `connection_pool` | `~> 2.4` | — | Pool de conexões (Redis/Sidekiq) |
| `bootsnap` | `~> 1.18` | — | Aceleração de boot Rails (pré-compilado na imagem Docker) |
| `devise` | `~> 5.0` | `5.0.4` | Autenticação de usuários |
| `omniauth-shibboleth` | — | `omniauth 2.4.2` | SSO federado via Shibboleth (CAFe/UFG) |
| `net-ldap` | `~> 0.16.0` | — | Autenticação institucional via LDAP |
| `simple_captcha2` | — | — | Captcha em formulários públicos (feedback/cadastro) |
| `paperclip` | git `leo-souza/paperclip` | `6.1.0` | Upload e processamento de anexos (`Repository`, `AlbumPhoto`, `Banner`, etc.) |
| `aws-sdk-s3` | `~> 1.208` | `1.246.0` | Integração S3/Ceph (uploads, ZIPs de álbum, presigned URLs) |
| `fog-aws` | — | — | Dependência do `asset_sync` para sincronismo de assets em S3 |
| `asset_sync` | — | — | Sincronização de assets compilados com bucket S3 |
| `searchkick` | `~> 4.3.0` | `4.3.1` | Busca full-text de páginas/notícias |
| `elasticsearch` | `~> 7.6.0` | `7.6.0` | Cliente Elasticsearch |
| `oj` | — | — | Parser JSON de alta performance |
| `sprockets` / `sprockets-rails` | `3.7.2` / `3.4.2` | `3.7.2` | Asset pipeline clássico |
| `sassc-rails` / `terser` | `2.1.2` / `~> 1.1.12` | — | Compilação SCSS e minificação JS |
| `non-stupid-digest-assets` | `~> 1.0.11` | — | Geração de assets sem digest (TinyMCE/estáticos) |
| `active_model_serializers` | — | `0.10.16` | Serialização JSON da API v1 |
| `activemodel-serializers-xml` | — | — | Exportação/importação XML (backups de site) |
| `rswag` / `rswag-specs` | — | `2.17.0` | Documentação interativa Swagger/OpenAPI (`/api-docs`) |
| `acts-as-taggable-on` | `~> 13.0` | `13.0.0` | Categorias/tags em páginas e notícias |
| `kaminari` | `~> 1.2.0` | `1.2.2` | Paginação |
| `simple_form` | `~> 5.0.2` | `5.0.3` | Builders de formulário HTML |
| `gretel` | `~> 3.0.9` | — | Breadcrumbs (`config/breadcrumbs/`) |
| `rails-observers` | `~> 0.1.5` | — | Suporte legado a observers |
| `zip-zip` (`rubyzip`) | `~> 0.3` | `2.3.2` | Geração de arquivos ZIP de álbuns |
| `nori` | — | — | Parser XML (importação de backups) |
| `prawn` / `prawn-table` | `~> 2.0.1` / `~> 0.2.1` | — | Geração de PDFs (ex.: relatórios/estatísticas) |
| `redcarpet` | `~> 3.5.1` | — | Renderização Markdown |
| `rollbar` | — | `3.4.0` | Rastreamento de exceções em produção |
| `useragent` | `~> 0.16` | — | Detecção de navegador/bot |
| `rails-html-sanitizer` | `~> 1.6` | — | Sanitização de HTML |

---

## 3. Dependências Frontend / Assets (via RubyGems e Vendored)

| Gem / Pacote | Versão | Origem |
|--------------|--------|--------|
| `jquery-rails` | `4.6.1` | RubyGems |
| `jquery-ui-rails` | `~> 8.0` | RubyGems |
| `bootstrap-sass` | `3.4.1` | RubyGems |
| `font-awesome-rails` | `~> 4.7.0.5` | RubyGems |
| `cropper-rails` | `~> 2.3.2.1` | RubyGems (recorte de imagens em `repositories#crop`) |
| `fullcalendar-rails` | — | RubyGems (calendário de eventos) |
| `momentjs-rails` | `~> 2.20.1` | RubyGems |
| `bootstrap-daterangepicker-rails` | `~> 3.0.4` | RubyGems |
| `clipboard-rails` | `~> 1.7.1` | RubyGems |
| `rails-assets-jquery` | `3.6.3` | **Vendored** (`vendor/gems/rails-assets-jquery-3.6.3`) |
| `rails-assets-select2` | `3.5.4` | **Vendored** (`vendor/gems/rails-assets-select2-3.5.4`) |
| `rails-assets-tinymce` | `4.8.5` | **Vendored** (`vendor/gems/rails-assets-tinymce-4.8.5`) |

> Nota: As três gems `rails-assets-*` foram vendorizadas localmente porque `rails-assets.org` foi descontinuado.

---

## 4. Rails Engines Internos (`vendor/engines/*`)

Carregados dinamicamente pelo `Gemfile` (`Dir.glob('vendor/engines/*')`) e opcionalmente estendidos via `Gemfile-ext`:

| Engine | Caminho | Domínio |
|--------|---------|---------|
| `acadufg` | `vendor/engines/acadufg` | Integração acadêmica específica da UFG |
| `calendar` | `vendor/engines/calendar` | Agenda e eventos institucionais |
| `feedback` | `vendor/engines/feedback` | Fale Conosco / grupos e mensagens de contato |
| `journal` | `vendor/engines/journal` | Notícias, agendamento de publicação e newsletters |
| `sticker` | `vendor/engines/sticker` | Banners e carrosséis promocionais |

---

## 5. Dependências de Desenvolvimento e Testes

### Ruby (`Gemfile`)
- `rspec-rails` (`8.1.0`), `factory_bot_rails` (`6.5.1`), `shoulda-matchers` (`~> 6.5`), `rails-controller-testing`
- `capybara` (`3.38.0`), `selenium-webdriver` (`~> 4.0`)
- `pry-rails`, `pry-byebug`, `dotenv-rails` (`~> 2.7.5`), `better_errors`, `binding_of_caller`, `letter_opener`, `bullet`

### Node.js (`package.json`)
- `@playwright/test` (`~1.60.0`) — testes E2E e smoke tests (`npm run test:e2e`, `npm run test:smoke`)

---

## 6. Dependências de Sistema Operacional (`docker/Dockerfile`)

- `imagemagick`, `libmagickwand-dev`, `libpng-dev`, `ghostscript`, `gsfonts`, `fonts-dejavu-core` (processamento de imagens/PDF pelo Paperclip)
- `libpq-dev` (driver nativo PostgreSQL)
- `nodejs` (runtime JS para asset pipeline/Terser)
- `file` (identificação de MIME type no Paperclip)
- `tzdata`, `ntpdate` (`TZ=America/Sao_Paulo`)

---

## 7. Alertas Técnicos Relevantes

1. **Rails 8.1.4.1 com `config.load_defaults 5.0` e `paperclip` (fork git `leo-souza/paperclip`):** o projeto passou por modernização de Ruby/Rails mantendo bibliotecas legadas com shims de compatibilidade em `config/initializers/` (`active_model_errors_legacy_options.rb`, `active_record_strict_loading_compat.rb`, `sprockets_deprecation_compat.rb`, `uri_legacy_escape.rb`).
2. **Dupla dependência de jQuery:** `jquery-rails` e `rails-assets-jquery` (3.6.3) coexistem no `Gemfile`.
3. **Dependências externas críticas em runtime:** PostgreSQL, Redis, S3/Ceph (armazenamento de arquivos, álbuns e assets), Elasticsearch (opcional/searchkick), LDAP/Shibboleth (autenticação institucional), SMTP (e-mails) e Rollbar (erros).
