# Análise Técnica de Código — Weby

> Gerado pelo **Arqueólogo** (Reversa v1.3.6) em `2026-12-08` (re-extração consolidada)
> Nível: `completo` | Escala de confiança: 🟢 CONFIRMADO | 🟡 INFERIDO | 🔴 LACUNA

---

## Resumo Executivo

A análise de código dos **7 módulos** do Weby mapeou **37 tabelas** no schema PostgreSQL (`db/schema.rb`), **25 models de domínio no core**, **5 Rails Engines em `vendor/engines/`**, **10 controllers de API REST v1**, **16 componentes de layout**, **9 temas**, **4 jobs Sidekiq operacionais** (`GenerateAlbumZipJob`, `CleanupAlbumZipCacheJob`, `PurgeExpiredAlbumZipCachesJob`, `SyncViewsJob`), **4 rake tasks** e **92 arquivos de specs RSpec**.

### Principais Achados Críticos (Segurança e Dívida Técnica — Atualizado em 2026-12-08)
1. 🟢 **Eliminação de `eval()` sobre strings do banco (DT-01 — Resolvida)** — `Role#permissions_hash`, `Skin#variables_map`, `Component#settings_map`, `Component.import`, views de compartilhamento, `MenuAccessibilityComponent`, boot de extensões e `statistics.index.js` deixaram de usar `eval()` e passaram a usar `Weby::SafeHashSerializer` (JSON canônico + leitura AST `Ripper.sexp` retrocompatível).
2. 🟢 **Whitelist estática em `count_click` (DT-02 — Resolvida)** — `ApplicationController#count_click` (`app/controllers/application_controller.rb:70,255-267`) não executa mais `constantize` arbitrário; aceita somente `CLICKABLE_MODELS` (`'banner' => Sticker::Banner`) com ID estritamente numérico, respondendo `400 Bad Request` para entradas inválidas.
3. 🟢 **Sanitização de ordenação SQL (DT-03 — Resolvida)** — `Page.get_pages_db`, `Sites::AlbumsController#get_albums`, `Journal::News.get_news_db`, `Calendar::Event.get_events_db` e as 4 lixeiras administrativas validam coluna e direção via `Weby::SortSanitizer` contra whitelists explícitas.
4. 🟡 **Autenticação API v1 (DT-04 — Parcial)** — `API::V1::SitesController#update` foi envolvido em `ActiveRecord::Base.transaction` com rollback integral em erro; `API::V1::BaseController#authenticate_app` continua sem validar `active: true` por decisão de compatibilidade (Q-03).
5. 🟢 **Bug LDAP e senha Shibboleth (DT-06 — Resolvida)** — `SessionsController#create` corrigido para `ldap_email.match?` com `Regexp.escape`; `OmniauthCallbacksController#shibboleth` e `SessionsController` agora geram senhas aleatórias com `"A#{SecureRandom.hex(32)}"`.
6. 🟢 **Calendar::Event (DT-06 — Resolvida)** — `Calendar::Event#sync_fields` lê via `YAML.safe_load(value, permitted_classes: [])` restrito a array de strings e `same_date?` possui definição única.
7. 🟢 **Busca Elasticsearch sob Ruby 3.3 (BUG-20261208-K4M9 — Resolvida)** — `Weby::ElasticQueryHelper` corrigido para enviar `**kwargs` ao Searchkick, normalizar paginação (`DEFAULT_PER_PAGE = 25`) e degradar automaticamente para SQL via `with_db_fallback`.

---

## Módulo 1: `multisite_core`

**Caminho:** `app/models/site.rb`, `app/models/skin.rb`, `app/models/style.rb`, `app/models/activity_record.rb`, `app/controllers/application_controller.rb`, `app/controllers/sites/admin/backups_controller.rb`, `lib/weby/{multisites,subdomain,global_domain,views_sync_service,settings,cache}.rb`

### 1.1 Resolução Multi-Tenant (`Weby::Subdomain` e `ApplicationController#current_site`)
- 🟢 **Domínios externos (`is_external_site?`):** qualquer host que não seja `localhost`, `127.0.0.1`, `*.localhost` e não contenha `Weby::Settings::Weby.domain` é tratado como site externo. `find_external_site` remove `www.`, quebra pelo primeiro `.` e busca `Site.active.where(parent_id: nil).find_by_name_and_domain(sites[0], sites[1..-1].join('.'))`.
- 🟢 **Subdomínios e Subsites (`find_site`):**
  - 1 segmento (`portal`) → site raiz (`Site.active.where(parent_id: nil).find_by_name('portal')`).
  - 2 segmentos (`sub.portal`) → site pai + subsite ativo (`site.subsites.active.find_by_name('sub')`).
  - Domínio raiz sem subdomínio → redireciona para `Weby::Settings::Weby.root_site` se configurado; caso contrário cai em `Weby::GlobalDomain` (`sites#index` e `/admin`).
- 🟢 **Sessão cross-subdomain (`set_tld_length`):** ajusta `request.session_options[:tld_length]` dinamicamente para domínios externos.
- 🟢 **Thread-local cache por requisição (`Weby::Cache.request`):** preenchido em `set_global_vars` (`domain`, `subdomain`, `port`, `current_user`) e limpo em `after_action :weby_clear`.

### 1.2 Skins, Temas e Estilos (`Skin`, `Style`)
- 🟢 Um `Site` pode ter várias `Skin`s (instâncias configuradas de um tema base em `lib/weby/themes/*`), com exatamente uma ativa (`active: true`, fallback `Skin.new` e tema `'weby'`).
- 🟢 `Style` permite CSS customizado por skin e **seguimento entre sites (`style_id`)**: um site pode seguir o CSS de outro site que use o mesmo tema (`not_followed_by`), sendo proibido seguir estilo próprio ou seguir estilo que já é seguidor (`self_relation`). Ao destruir um site (`Site#before_destroy`), `copy_styles_to_followers` copia o CSS para os seguidores antes de apagar.
- 🟢 `Skin#components_yml` exporta a árvore de `root_components` em YAML sanitizando IDs específicos (`menu_id`, `sel_site`, `repository_id`).

### 1.3 Auditoria (`ActivityRecord`) e Contagem de Visualizações (`ViewsSyncService`)
- 🟢 `record_activity` grava usuário, site, IP, user-agent, controller, action, params e `differences` (JSONB) via `ActivityRecord.extract_changes(loggeable)`, que inspeciona `saved_changes` do model principal, de seus `i18ns` e das tabelas de junção (`news_sites`, `event_sites`, `banner_sites`), filtrando `IGNORED_ATTRIBUTES` (senhas, tokens, `view_count`).
- 🟢 **Buffer de visualizações via Redis (`count_view` + `Weby::ViewsSyncService`):**
  - Ignora contexto admin, status ≠ 200, bots (`Weby::Bots.is_a_bot?`) e requisições não-HTML (exceto `@album_photo` em XHR).
  - Incrementa hashes Redis em pipeline (`weby:views:sites`, `weby:views:pages`, `weby:views:albums`, `weby:views:album_photos`, `weby:views:news`, `weby:views:events`).
  - Agenda `SyncViewsJob` no máximo 1 vez a cada 5 minutos usando lock distribuído `SET weby:views:sync_scheduled 1 NX EX 300`.
  - Fallback síncrono direto ao PostgreSQL (`increment_views_in_db`) caso Redis esteja ausente ou falhe.
  - `sync_model` lê o hash, subtrai atomicamente `hincrby(key, id, -val)` antes de atualizar `view_count = COALESCE(view_count, 0) + val` no PostgreSQL (evitando perda de incrementos concorrentes) e remove entradas `<= 0`.

### 1.4 Backup e Importação (`Sites::Admin::BackupsController`)
- 🟢 Exporta seletivamente `pages`, `own_news`, `events`, `repositories`, `own_banners`, `menus`, `skins`, `extensions`, `locales`, `messages` em JSON ou XML, empacotando opcionalmente arquivos do S3 (`up/<site_id>/`) ou locais (`public/up/<site_id>`) num ZIP síncrono em `tmp/<site_id>/`.
- 🟢 Importação usa `Nori` (XML) ou `JSON.parse`, mapeando IDs antigos→novos em instância isolada por requisição (`Weby::ImportContext`, thread-safe sob Puma multi-thread; substituiu a variável global `Import::Application::CONVAR`). `Extension.import` escopa unicidade ao `site_id` destino.

---

## Módulo 2: `auth_rbac`

**Caminho:** `app/models/{user,role,auth_source,user_login_history}.rb`, `app/controllers/{sessions,omniauth_callbacks,registrations,passwords,profiles}_controller.rb`, `lib/weby/rights.rb`, `lib/weby/config/{rights,roles}.yml`

### 2.1 Fluxos de Autenticação (3 Provedores)
- 🟢 **Devise local (banco):** suporta login por `login` ou `email` (case-insensitive via `find_first_by_auth_conditions`). Regra de senha: mínimo 4 caracteres contendo ao menos 1 número, 1 maiúscula e 1 minúscula.
- 🟢 **Migração transparente Authlogic → BCrypt (`User#valid_password?`):** ao receber `BCrypt::Errors::InvalidHash`, calcula `SHA512` iterado 20 vezes com `password_salt`; se bater, reatribui `self.password = password` para re-hashear em BCrypt no próximo save.
- 🟢 **LDAP institucional (`SessionsController#create`):** quando `Weby::Settings::Ldap.host` está configurado:
  1. Conecta via `Net::LDAP` (`simple_tls` se `ldaps == 'true'`, usando conta de serviço `ldap.account`).
  2. Busca entrada filtrando `attr_login == login` AND `attr_password == prefixo + SHA1.base64digest(pass) + sufixo`.
  3. Se não encontrar no LDAP → fallback para banco local (`User.find_by_login` + `valid_password?`).
  4. Se encontrar no LDAP e já existir `AuthSource(source_type: 'ldap')` → se `force_ldap_login == 'true'`, invalida senha local (`clear_password!`), autentica e grava `UserLoginHistory`.
  5. Se encontrar no LDAP sem `AuthSource` → guarda dados na sessão e direciona o usuário para vincular conta existente (`link_user`, exigindo e-mail igual) ou criar nova conta (`new_user`, já confirmada com senha aleatória).
- 🟢 **SSO Federado Shibboleth / CAFe (`OmniauthCallbacksController#shibboleth` + `SessionsController#shib_login`):**
  1. Lê cabeçalhos Apache/Shibboleth `HTTP_SHIB_INETORGPERSON_MAIL`, `CN` e `SN`.
  2. Localiza ou cria usuário confirmado.
  3. Gera código one-time (`SecureRandom.hex(16)`) em `AuthSource(source_type: 'shibboleth')` e redireciona para `Weby::Settings::Cafe.login_host/shib_login/:hash`.
  4. `shib_login` autentica o usuário, invalida `source_login = nil` e registra `UserLoginHistory`.

### 2.2 Modelo RBAC Multi-Tenant (`Role`, `Weby::Rights`, `ApplicationController#test_permission`)
- 🟢 **4 níveis de autoridade:**
  1. **Superadmin global (`user.is_admin == true`):** acesso irrestrito a tudo, inclusive `/admin` global e `restrict_theme`.
  2. **Admin local do site (`Role` com `permissions == 'Admin'` e `site_id == current_site.id`):** acesso total ao site, EXCETO `skins` quando `current_site.restrict_theme == true`.
  3. **Papéis customizados por site ou globais (`site_id == current_site.id` ou `site_id IS NULL`):** coluna `permissions` armazena string Ruby Hash (`{"pages" => ["index", "edit"], ...}`), expandida em `@current_rights` via `Weby::Rights.actions(controller, right)` a partir de `lib/weby/config/rights.yml` + `vendor/engines/*/lib/weby/config/rights.yml`.
  4. **Visitante anônimo:** acesso somente leitura às rotas públicas de sites ativos e conteúdo publicado.
- 🟢 **Bloqueio de exclusão de usuário:** `User` possui `dependent: :restrict_with_error` em `pages`, `repositories`, `news`, `banners` e `events`, impedindo apagar autores com conteúdo publicado.

---

## Módulo 3: `cms_pages_menus`

**Caminho:** `app/models/{page,menu,menu_item,repository,posts_repository,component}.rb`, `app/models/concerns/{trashable,has_slug,page_elastic,own_repository,has_categories}.rb`, `lib/weby/content_i18n/*`, `lib/weby/components/*`, `lib/weby/themes/*`

### 3.1 Internacionalização de Conteúdo (`Weby::ContentI18n`)
- 🟢 Mixin `weby_content_i18n :title, :text, required: :title` cria dinamicamente associação `has_many :i18ns` (ex.: `page_i18ns`, `album_i18ns`, `journal_news_i18ns`, `calendar_event_i18ns`, `menu_item_i18ns`) com fallback automático de idioma para o locale ativo da requisição.

### 3.2 Páginas, Lixeira e Busca (`Page`, `Trashable`, `HasSlug`)
- 🟢 `Page` suporta soft-delete (`deleted_at` via `Trashable`, com `recycle_bin`, `recover`, `empty_bin`), slugs amigáveis (`/p/:slug` e redirect legado `/pages/:id-:title`) e validação cross-tenant (`should_be_own_files` garante que `related_files` pertencem ao mesmo `site_id`).
- 🟢 **Busca dual (Elasticsearch / PostgreSQL):** quando `ENV['ELASTICSEARCH_URL']` está presente, inclui `PageElastic` (Searchkick) e delega para `get_pages_es` via `Weby::ElasticQueryHelper.with_db_fallback` (enviando `**kwargs` no Ruby 3.3 e normalizando `page`/`per_page` com padrão 25); caso a variável esteja ausente ou ocorra erro no Elasticsearch/Searchkick, degrada automaticamente para `get_pages_db` (`with_search` SQL suportando modos `0`, `1` e `2`, com ordenação sanitizada por `Weby::SortSanitizer`).

### 3.3 Menus Hierárquicos e Repositório de Arquivos (`Menu`, `MenuItem`, `Repository`)
- 🟢 `MenuItem` é uma árvore auto-referenciada (`parent_id`), com `target` polimórfico (Page, News, Event, Album, etc.) ou `url` externa. Alterar `publish` ou `menu_id` propaga em cascata para todos os `children` (`after_save :save_childrens`). O cache de menus do site é invalidado por chave baseada em `site.updated_at` (`site:<id>:global_menus:<ts>`, TTL 30 min) alimentada por `belongs_to :menu, touch: true`.
- 🟢 `Repository` usa Paperclip com 5 estilos (`o` original, `t` 160x160#, `i` 95x70, `l` 190x140, `m` 400x300), sem validação de MIME (`do_not_validate_attachment_file_type`), unicidade de `archive_file_name` por site (considerando itens na lixeira via `unscoped`), auto-incremento de sufixo (`increment_filename`) e recorte de imagens (`crop`).

### 3.4 Motor de Componentes e Temas (`Component`, `lib/weby/components/`, `lib/weby/themes/`)
- 🟢 **16 componentes no core** (`albums_list`, `blank`, `breadcrumb`, `components_group`, `feed`, `gov_bar`, `image`, `institutional_links`, `menu`, `menu_accessibility`, `menu_i18n`, `news_as_home`, `photo_slider`, `search_box`, `text`, `youtube_wrap`) + **8 componentes nas engines** (`event_list`, `front_news`, `news_list`, `newsletter`, `subsite_front_news`, `weby_news_slider`, `weby_tag_cloud`, `banner_list`).
- 🟢 Componentes aninham-se recursivamente quando `name == 'components_group'` (filhos usam `place_holder = parent.id.to_s`). Ao excluir um grupo, os filhos são excluídos (`delete_children`) ou promovidos ao `place_holder` do pai preservando ordem (`handle_children`).
- 🟢 **9 temas** em `lib/weby/themes/` (`alternative`, `jornal`, `level2`, `level3`, `portal`, `this2`, `ufg`, `ufg2`, `weby`) definem placeholders de layout, variáveis de cor e templates de componentes.

---

## Módulo 4: `albums_gallery`

**Caminho:** `app/models/{album,album_photo,album_tag}.rb`, `app/controllers/sites/{albums,album_photos}_controller.rb`, `app/controllers/sites/admin/{albums,album_photos,album_tags}_controller.rb`, `lib/weby/album_zip_service.rb`, `app/jobs/{generate_album_zip_job,sync_views_job}.rb`, `lib/weby/extensions/gallery.rb`

### 4.1 Modelagem e Regras de Negócio (`Album`, `AlbumPhoto`, `AlbumTag`)
- 🟢 `gallery` é uma extensão embutida no core (`settings: [:from_core, :photos_limit, :show_author, :show_created_at, :limit_photo_size]`).
- 🟢 `Album` exige `cover_photo` presente, slug compatível com `SLUG_PATTERN` (`^[a-z0-9-]*[a-z]+[a-z0-9-]*$`), valida limite máximo de fotos configurado na extensão (`photos_limit`) e mantém `photos_count` sincronizado via callbacks.
- 🟢 `AlbumPhoto` gera 3 variantes via Paperclip (`o` original q80, `t` 200x200# q70, `f` 600x450 q70) em bucket S3 dedicado (`STORAGE_*_ALBUM`, com fallback para storage padrão/local), rejeita nomes duplicados no mesmo álbum (`check_duplicate_filename` + `throw :abort`), limita tamanho a 1 MB quando `limit_photo_size == 1` (senão 100 GB) e garante capa única em transação (`make_cover!`).

### 4.2 Galeria Pública, Lightbox e Contagem de Visualizações por Foto
- 🟢 `Sites::AlbumsController#show` pagina fotos em blocos de 30 (ajustando para múltiplo de 3 exceto na última página), entrega manifesto `@all_photos_json` com todas as fotos para navegação contínua no Lightbox (layout Masonry estilo Unsplash com capa de fundo hero centralizada) e soma visualizações persistidas + pendentes no Redis (`ViewsSyncService.pending_counts`).
- 🟢 `POST /a/:album_id/album_photos/:id/register_view` (`Sites::AlbumPhotosController#register_view`) filtra bots/user-agent vazio, incrementa `weby:views:album_photos` via `ViewsSyncService.increment_photo_view!` e devolve `{ views: total }` em JSON para atualização imediata na UI. `skip_after_action :count_view` evita contagem duplicada.

### 4.3 Download ZIP Assíncrono e Ciclo de Vida de Cache (`Weby::AlbumZipService` + Jobs)
- 🟢 **Versionamento e TTL de cache:** `version = "#{album.updated_at.to_i}_#{photo_count}_#{max_photo_ts}"` invalida o ZIP quando qualquer foto ou metadado muda; além disso, `cached_ready?` valida a idade do artefato contra `ALBUM_ZIP_CACHE_TTL_DAYS` (padrão **1 dia**, `DEFAULT_CACHE_TTL_DAYS = 1`).
- 🟢 **Prefixo dedicado e retrocompatibilidade:** novos caches S3/MinIO/Ceph são gravados sob `cache/albums/<site_id>/<album_id>/album_<version>.zip` (`CACHE_PREFIX_ROOT = 'cache/albums/'`), mantendo purga retrocompatível do prefixo legado `up/<site_id>/albums/<album_id>/cache/`.
- 🟢 **Fluxo assíncrono e limpeza automática:**
  1. `POST /a/:id/prepare_download` bloqueia bots/crawlers, rejeita álbum vazio (422) e chama `enqueue_if_needed!` (que também dispara `schedule_expired_cleanup!`).
  2. Se o ZIP já existe dentro do TTL em S3 ou local (`tmp/album_zips/`), retorna `{ status: 'ready', download_url: ... }`.
  3. Caso contrário, adquire lock Redis `SET weby:album_zip_lock:<site>:<album>:<ver> 1 NX EX 600` (TTL 10 min), grava status `processing` (TTL 24h) e enfileira `GenerateAlbumZipJob` na fila prioritária `zip_downloads` (retry exponencial, 3 tentativas).
  4. O job streama fotos originais do S3 para um ZIP em `Dir.mktmpdir`, faz upload para `cache/albums/...`, executa `cleanup_stale_caches!(keep_version: active_version)` para remover versões antigas, chama `schedule_expired_cleanup!` e atualiza status para `ready`.
  5. Alterações/exclusões em `Album` e `AlbumPhoto` disparam `CleanupAlbumZipCacheJob` (`after_commit`, atraso `PRESIGNED_URL_TTL` em edições e imediato em exclusão); varreduras periódicas de expiração rodam via `PurgeExpiredAlbumZipCachesJob` com trava Redis `weby:album_zip:expired_sweep_scheduled` e hook de inicialização em `config/initializers/sidekiq.rb`. Rake tasks manuais: `weby:albums:cleanup_stale_zips` e `weby:albums:purge_expired_zips` (`DRY_RUN=1` padrão).

---

## Módulo 5: `api_v1`

**Caminho:** `app/controllers/api/{api_controller.rb,v1/*.rb}`, `app/models/app.rb`, `app/serializers/*.rb`, `swagger/v1/swagger.yaml`, `spec/requests/api/v1/*`

- 🟢 Montada sob `Weby::GlobalDomain` em `/api/v1` (padrão JSON) e documentada em `/api-docs` via Rswag (`swagger/v1/swagger.yaml`).
- 🟢 **Autenticação:** headers `weby-api-token` + `weby-app-code` (ou query params equivalentes) validados contra tabela `apps` (`has_secure_token :api_token`). ⚠️ Não verifica `active: true`; não autentica usuário final (`authenticate_api_user` pendente).
- 🟢 **Recursos expostos (10 controllers):**
  - `GET /api/v1` (discovery), `GET /api/v1/locales`, `GET /api/v1/themes`, `GET /api/v1/groupings`, `GET /api/v1/menus`, `GET /api/v1/users/find`
  - `CRUD /api/v1/sites` (criação transacional exigindo `managers` e `theme`, cria skin ativa, popula componentes do tema e semeia papéis padrão via `Weby::Rights.seed_roles`; atualização de `managers` recria `local_admin` role; exclusão via `unscoped_destroy!`)
  - `GET/POST/PATCH /api/v1/menu_items`, `GET/POST/PATCH /api/v1/pages`, `GET/PATCH /api/v1/components`
- 🟢 **Serializers (`ActiveModel::Serializers`, adapter `:json`):** `SiteSerializer`, `PageSerializer`, `UserSerializer`, `UserEnroleSerializer`.

---

## Módulo 6: `extensions_engines`

**Caminho:** `app/models/extension.rb`, `lib/weby/extension.rb`, `vendor/engines/{journal,calendar,feedback,sticker,acadufg}/`

### 6.1 Mecanismo de Registro e Isolamento por Site
- 🟢 Na inicialização (`config/initializers/weby.rb`), o core carrega `vendor/engines/*/init.rb` e `lib/weby/extensions/*.rb`, registrando instâncias `Weby::Extension` em `Weby.extensions`.
- 🟢 No `config/routes.rb`, cada engine é montada dinamicamente sob `constraints(extension)`: `Weby::Extension#matches?(request)` verifica se o `current_site` possui registro em `extensions` para aquele nome, bloqueando rotas da extensão em sites onde ela não foi ativada.
- 🟢 `Extension` usa metaprogramação em `after_find` para expor chaves de `settings` (JSONB) como getters/setters e predicados `show_*?`.

### 6.2 Inventário dos 5 Rails Engines
| Engine | Status de Registro | Entidades Principais | Funcionalidades Chave |
|--------|--------------------|----------------------|-----------------------|
| **`journal`** | 🟢 Ativo (`init.rb`) | `Journal::News`, `NewsSite`, `Newsletter`, `NewsletterHistories` | Notícias com fluxo `draft`/`review`/`published`, agendamento por `date_begin_at`/`date_end_at`, capa (`front`) com ordenação (`NewsPositionObserver`), compartilhamento multi-site (`journal_news_sites`), soft-delete (`Trashable`), busca dual ES/DB, envio de newsletters com confirmação por token e histórico. 6 componentes de layout. |
| **`calendar`** | 🟢 Ativo (`init.rb`) | `Calendar::Event`, `EventSite` | Agenda institucional (`regional`/`national`/`international`), feed FullCalendar JSON, compartilhamento entre sites (`share_with`, `parent_event_id` com `ON DELETE CASCADE`, `sync_fields` via YAML), soft-delete, busca dual ES/DB. 1 componente (`event_list`). |
| **`sticker`** | 🟢 Ativo (`init.rb`) | `Sticker::Banner`, `BannerSite` | Banners promocionais com vigência (`date_begin_at`/`date_end_at`), compartilhamento multi-site (`shareable`), ordenação (`BannerSitePositionObserver`), contagem de cliques (`click_count`), destino polimórfico ou URL, API pública JSON (`/banners`). 1 componente (`banner_list`). |
| **`feedback`** | 🟢 Ativo (`init.rb`) | `Feedback::Group`, `Feedback::Message` | Formulário público Fale Conosco protegido por `SimpleCaptcha`, roteamento de mensagens para múltiplos grupos de destinatários por e-mail (`feedback_messages_groups`), marcação de leitura (`read_status`). |
| **`acadufg`** | 🟡 Desativado (`init.rb` comentado!) | `Acadufg::Setting` | Integração acadêmica específica da UFG (`programa_id` por site). Código e rota permanecem no repositório, mas registro em `init.rb` está comentado. 🔴 **LACUNA:** confirmar se o módulo `acadufg` está oficialmente descontinuado ou ativado apenas via `Gemfile-ext`/override em produção. |

---

## Módulo 7: `infra_assets_pipeline`

**Caminho:** `config/environments/production.rb`, `config/initializers/*`, `lib/weby/assets.rb`, `docker/*`, `.gitlab-ci.yml`, `config/{puma,sidekiq,database}.yml`

### 7.1 Roteamento de Storage S3 e Isolamento de Assets (`Weby::Assets` + `production.rb`)
- 🟢 **Separação de 3 domínios de storage via ENV:**
  1. **Uploads gerais (`/up/<site_id>/...`):** `STORAGE_HOST`, `STORAGE_BUCKET`, `STORAGE_ACCESS_KEY`, `STORAGE_ACCESS_SECRET` (Paperclip default).
  2. **Fotos e ZIPs de Álbuns (`/up/<site_id>/albums/<album_id>/...`):** `STORAGE_HOST_ALBUM`, `STORAGE_BUCKET_ALBUM`, `STORAGE_ACCESS_KEY_ALBUM`, `STORAGE_ACCESS_SECRET_ALBUM` (com fallback para uploads gerais).
  3. **Assets estáticos (`/assets/...`):**
     - Se `ASSETS_LOCAL=true`: `AssetSync` é desabilitado, `public_file_server` é habilitado no Puma, `asset_host_for` retorna `nil` para assets (servidos localmente pelo container) mantendo URLs S3 para `/up/*` — permitindo ambientes de homologação conectados ao S3 de produção sem sobrescrever assets de produção.
     - Se `ASSETS_LOCAL != true`: usa `STORAGE_*_ASSETS` (com fallback para `STORAGE_*`) tanto no `AssetSync` (precompile) quanto no `Weby::Assets.asset_host_for` (runtime). Suporta AWS virtual-host (`//bucket.host`) e Ceph/MinIO path-style (`//host/bucket`).

### 7.2 Cache, Filas, Containers e Pipeline CI/CD
- 🟢 **Cache & Jobs:** quando `REDIS_URL` está definido, Rails usa `:redis_cache_store` (timeouts curtos 1-2s, fallback resiliente via `error_handler`) e ActiveJob usa `:sidekiq` (filas `zip_downloads:2`, `default`); sem Redis, degrada para `:file_store` e `:async`.
- 🟢 **SSL interno opcional (`docker/entrypoint.sh`):** se `PUMA_SSL_ENABLED=true`, gera certificado RSA-2048 self-signed com lock de arquivo (`.ssl.lock`) e escrita atômica antes de iniciar o Puma.
- 🟢 **Pipeline GitLab CI (Kaniko Zero-Trust):** `base` (`docker/Dockerfile`, Ruby 3.3.14-slim-bookworm + Bootsnap precompile) → `precompile` (`assets:precompile`, preserva `public/assets/` quando `ASSETS_LOCAL=true`, senão mantém apenas `.sprockets-manifest-*.json`) → `attach-assets` (`docker/Dockerfile-gitlab`) → `deploy` (webhook `sysadmin/ci-cd`).
- 🟢 **Shims de compatibilidade Rails 8:** 4 initializers preservam comportamento Rails 5/6 (`active_model_errors_legacy_options.rb`, `active_record_strict_loading_compat.rb`, `sprockets_deprecation_compat.rb`, `uri_legacy_escape.rb`) além do patch `CHECKS` no `paperclip.rb`.
