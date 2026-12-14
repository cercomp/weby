# Adendo 007: Extensão Opcional de Encurtador de URLs (`shortener`)

- **Data:** 2026-12-14
- **Contexto afetado:** `nucleo-multissite` / `extensoes-e-engines`
- **Tipo:** Nova funcionalidade opcional por site

## Motivação

Facilitar o compartilhamento e envio de qualquer link publicado nos portais Weby (páginas, notícias, eventos, álbuns e demais URLs institucionais) por meio de URLs curtas gerenciáveis por site, mantendo a funcionalidade opcional via sistema de Extensões.

## Comportamento Estabelecido

1. **Extensão Core Opcional (`shortener`):**
   - Registrada em `lib/weby/extensions/shortener.rb` com `SETTINGS = [:from_core, :allow_external_urls]`.
   - Ativada ou desativada individualmente por site em **Admin -> Extensões** (`Sites::Admin::ExtensionsController`).
   - Permissões granulares em `lib/weby/config/rights.yml` sob `rights.short_urls` (`index`, `new`/`create`/`quick_create`, `edit`/`update`/`toggle`, `destroy`/`destroy_many`).

2. **Modelo e Segurança (`ShortUrl` / tabela `short_urls`):**
   - Migração `db/migrate/20261214170000_create_short_urls.rb` com índice único composto `[:site_id, :code]`.
   - Geração automática de código seguro (6 caracteres alfanuméricos sem ambiguidade visual) ou slug customizado (`[a-zA-Z0-9_-]{2,64}`), bloqueando códigos reservados do sistema (`admin`, `api`, `events`, `news`, etc.).
   - Validação estrita de URL de destino: aceita caminhos internos (`/e/...`, `/n/...`, `/p/...`) e URLs `http(s)` do próprio site/domínio institucional; bloqueia `javascript:`, `data:`, URLs protocol-relative (`//`), injeção CRLF e loops (`/r/<code>`).
   - Domínios externos só são permitidos quando o administrador ativa explicitamente `allow_external_urls` nas configurações da extensão do site.

3. **Redirecionamento Público e Painel Administrativo:**
   - Rota pública `GET /r/:code` (`Sites::ShortUrlsController#redirect`): exige extensão `shortener` ativa no site e registro ativo/não expirado; retorna `302 Found` com `Cache-Control: no-store` e incrementa `clicks_count` atomicamente apenas para acessos não-bot (`Weby::Bots`).
   - Painel em `/admin/shortener` e `/admin/short_urls` com busca, ordenação via `Weby::SortSanitizer`, ativação/desativação, expiração opcional, estatística de cliques e botão de cópia rápida.
   - Integração no compartilhamento (`SitesHelper#render_social_share`): usa automaticamente a URL curta no WhatsApp quando já existente para o conteúdo atual, exibe botão "Copiar link curto" para visitantes e botão "Encurtar link" (via `POST /admin/short_urls/quick_create`, idempotente e protegido por CSRF/permissão) para editores autenticados.

## Arquivos Principais

- `lib/weby/extensions/shortener.rb`
- `db/migrate/20261214170000_create_short_urls.rb`
- `app/models/short_url.rb`
- `app/controllers/sites/short_urls_controller.rb`
- `app/controllers/sites/admin/short_urls_controller.rb`
- `app/views/sites/admin/short_urls/*`
- `app/views/extensions/shortener/admin/_form.html.erb`
- `app/assets/javascripts/short_urls.js`
- `app/assets/stylesheets/short_urls.scss`
- `app/helpers/sites_helper.rb`
- `spec/lib/weby/url_shortener_spec.rb`
