# Adendo 007: Compartilhamento Estilo YouTube e Encurtador Nativo de URLs

- **Data:** 2026-12-14
- **Contexto afetado:** `nucleo-multissite` (`SitesHelper#render_social_share`, `Sites::ShortUrlsController`, `Sites::Admin::ShortUrlsController`)
- **Tipo:** Nova funcionalidade nativa do núcleo Weby (sem necessidade de instalar extensão)
- **Commits:** `81dff511c`, `5c546a379`, `4add36ec3`

## Motivação

Facilitar o compartilhamento e envio de qualquer link publicado nos portais Weby (páginas, notícias, eventos e álbuns) com experiência estilo YouTube: ao clicar em **Compartilhar**, abre-se um modal com múltiplas opções de envio e a URL encurtada pronta para copiar ou compartilhar.

## Comportamento Estabelecido

1. **Funcionalidade Nativa do Weby:**
   - Disponível automaticamente em todos os sites sem necessidade de ativar extensão em Admin -> Extensões.
   - Painel administrativo nativo em `/admin/short_urls` acessível pelo menu lateral (`AdminMenuHelper#content_menu_items`), com permissões granulares em `lib/weby/config/rights.yml` (`rights.short_urls`).

2. **Modal de Compartilhamento Estilo YouTube (`SitesHelper#render_social_share` + `short_urls.js`):**
   - Exibido de forma consistente em todas as telas públicas de conteúdo: páginas (`/p/:id`), notícias (`/n/:id`), eventos (`/e/:id`), álbuns (`/a/:id`) e cards do calendário (`/events`).
   - `SitesHelper#social_share_position_for` respeita `top`, `middle` ou `bottom` quando configurado e usa `middle` como padrão caso a configuração legada esteja vazia ou `none`.
   - Ao clicar em **Compartilhar** (`[data-weby-share-trigger]`), abre um modal acessível (`role="dialog"`, suporte a teclado/Escape, layout *bottom sheet* em mobile e compatível com temas de alto contraste) contendo:
     - Canais de envio direto: **WhatsApp**, **Telegram**, **Facebook**, **X**, **LinkedIn**, **E-mail** e botão nativo **Mais** (`navigator.share` quando suportado).
     - Campo com a **URL encurtada** (`https://site/r/<codigo>`) e botão **Copiar** em 1 clique.
   - Se ainda não existir link curto para o conteúdo, o modal dispara automaticamente `POST /r/shorten` (protegido por CSRF, bloqueado para bots via `Weby::Bots` e restrito a caminhos públicos canônicos `/p/...`, `/n/...`, `/e/...`, `/a/...` sem query string para evitar duplicatas) e atualiza em tempo real tanto o campo de cópia quanto todos os botões de canais.

3. **Modelo, Redirecionamento e Segurança (`ShortUrl` / tabela `short_urls`):**
   - Migração `db/migrate/20261214170000_create_short_urls.rb` com índice único `[:site_id, :code]`.
   - Rota pública `GET /r/:code` (`Sites::ShortUrlsController#redirect`): redireciona com `302 Found` e `Cache-Control: no-store`, incrementando `clicks_count` atomicamente apenas para acessos não-bot.
   - Validações de segurança: bloqueia `javascript:`, `data:`, URLs protocol-relative (`//`), CRLF, códigos reservados (`admin`, `api`, `events`, etc.) e loops (`/r/<code>`).

## Arquivos Principais

- `db/migrate/20261214170000_create_short_urls.rb`
- `app/models/short_url.rb`
- `app/controllers/sites/short_urls_controller.rb`
- `app/controllers/sites/admin/short_urls_controller.rb`
- `app/helpers/sites_helper.rb`
- `app/helpers/admin_menu_helper.rb`
- `app/views/sites/pages/show.html.erb`
- `app/views/sites/albums/show.html.erb`
- `vendor/engines/journal/app/views/journal/news/show.html.erb`
- `vendor/engines/calendar/app/views/calendar/events/show.html.erb`
- `app/assets/javascripts/short_urls.js`
- `app/assets/stylesheets/short_urls.scss`
- `app/views/sites/admin/short_urls/*`
- `spec/lib/weby/url_shortener_spec.rb`
