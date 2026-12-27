# Adendo 008 — Modernização do `/admin`: Temas, Painel Global, Governança, Álbuns e Paginação

> **Data:** 2026-12-27
> **Commits de referência:** `5437a389e`, `ad164b59b`, `1bde2958e`, `4de4f2e03`
> **Escopo:** UI/UX do painel administrativo (`/admin`), portal público (`/`), governança de mídia, galeria de álbuns e paginação AJAX de componentes de notícias.

---

## 1. Sistema de Aparência do `/admin`

- **Sem novas dependências externas:** implementado em CSS Custom Properties (`app/assets/stylesheets/admin_appearance.scss`) + vanilla JS (`app/assets/javascripts/admin_appearance.js`), 100% compatível com Bootstrap 3.4, Sprockets 3.7 e engines locais (`journal`, `calendar`, `feedback`, `sticker`).
- **Script zero-FOUC:** inline no `<head>` de `app/views/layouts/application.html.erb`, restaurando preferências do `localStorage` antes do primeiro paint.
- **Recursos:**
  - **Modo de cor:** `light`, `dark`, `auto` (`prefers-color-scheme`), com suporte a tabelas `.table-striped`/`.table-hover`/`.table-bordered`, FullCalendar (`.fc-*`), `maxi_layout`, `sortable`, `select2`, modais, dropdowns, drawer de Ajuda (`#ch-drawer`), `roles-checkbox-list` e contraste da logo do Weby.
  - **4 temas alternativos:** `cercomp`, `ocean`, `emerald` (Cerrado), `slate` (Minimal).
  - **Largura do conteúdo:** presets `1200px` (`boxed`), `1440px` (`wide`), `100%` (`fluid`) e slider fino `1000px–2200px` (`custom`, `weby_admin_width_px`).
  - **Menu lateral (desktop `≥ 992px`):**
    - 3 modos: `expanded`, `icons` (trilho compacto com tooltips automáticos via `title`/`aria-label`) e `collapsed` (atalho `Alt+B`).
    - Redimensionamento por drag na borda direita (`#weby-sidebar-resizer`, `76px–380px`, `weby_admin_sidebar_px`, duplo clique restaura, suporte a teclado `←`/`→`/`Home`/`End`), entrando em modo compacto de ícones automaticamente abaixo de `140px`.
    - Substituição do `sticky.min.js` por `position: sticky; top: 16px;` nativo no `.sidebar-wrapper` (com `overflow-x: clip` em `html, body` e scrollbar oculta).
- **Cabeçalho e alinhamento:**
  - `.weby-header-inner` acompanha o mesmo `max-width` e `padding` de `#main.container-fluid` em todos os modos de largura.
  - Botão **Acessar site** permanece no `#header` enquanto ele está visível e aparece automaticamente no topo do menu lateral via `IntersectionObserver` (`data-weby-header-hidden="true"`) ao rolar a página.
  - Na listagem pública de sites (`weby_pages.html.erb`), `#header` foi alinhado a `#main.container`.
- **Acessibilidade:** *skip link* (`#main-content`), `<nav aria-label="Menu administrativo">`, botão único de menu mobile com alto contraste, foco visível (`:focus-visible`), `prefers-reduced-motion` preservando feedback sutil de cor/opacidade, contraste de placeholder WCAG AA (`#64748b`).
- **Menu global reorganizado:** `Plataforma` (Sites, Agrupamentos, Usuários, Aplicações), `Operação & Saúde` (Logs de Erro, Registros de atividade, Governança de Mídia) e `Sistema` (Notificações, Configurações).

## 2. Cabeçalhos Fixos em Todas as Tabelas (`/admin`)

- `.table-wrapper` e `.table-responsive` recebem `max-height: calc(100vh - 190px); overflow: auto;`.
- `table.table > thead > tr:first-child > th` utiliza `position: sticky; top: 0; z-index: 4;` com fundo sólido (`--weby-table-head`) e linha divisória via `box-shadow` em modo claro e escuro.

## 3. Painel Global do Weby (`GET /admin`)

- `ApplicationController#admin` agora aplica guarda `is_admin` e executa queries agregadas (sem N+1) para:
  - Contadores de **Sites** (total/ativos/inativos), **Usuários** (total/admins/bloqueados), **Páginas**, **Notícias**, **Álbuns/Fotos**, **Armazenamento** (`Repository` + `AlbumPhoto` e lixeira expirada) e **Erros (24h / total)**.
  - **Saúde da plataforma:** PostgreSQL, Redis (`ping` com timeout de 1s), libvips (WebP), ClamAV e versões Rails/Ruby.
  - **Top 5 sites por armazenamento**, **5 últimos logs de erro**, **8 atividades recentes globais** e **5 sites recentes**.
- View em `app/views/admin/admin.html.erb` (antes vazia), estilizada via `.global-dash-*` / `.gd-*` em `admin_appearance.scss`.

## 4. Governança de Mídia (`/admin/media_governance`)

- Padronização visual de cards (`.admin-users-summary`), busca (`form.search` + `.weby-search-group`, evitando quebra da lupa), tabela `.table-responsive` e paginação superior/inferior.
- Links contextuais por linha:
  - **Site:** abre o site público (`site_url(subdomain: ...)`).
  - **Repositório (arq.) e ação:** abre o repositório de arquivos (`site_admin_repositories_url`).
  - **Álbuns (fotos):** quando `> 0`, abre a galeria de álbuns (`site_admin_albums_url`).

## 5. Galeria de Álbuns (`/admin/albums/:id/edit`)

- Correções na aba **Fotos**:
  - Banner `#photos-counter` migrado de cores inline para classes `.photos-counter-banner` compatíveis com modo claro/escuro.
  - Dropzone corrigida para `data-target-input="input[type='file']#album_photo_image"` (evitando clique no `<input type="text" disabled>` do `.repo-template`).
  - Delimitação visual em cards (`.album-photo-tile`) com grid CSS responsivo (`repeat(auto-fill, minmax(230px, 1fr))`).
  - Novo rodapé `.album-photo-footer` abaixo da descrição: **Capa / Tornar capa** à esquerda e **Lixeira** à direita.
  - Contraste do campo **Slug** (`.input-group-addon` e `#album_slug`) corrigido no modo escuro.
- **Ordenação de fotos:**
  - Nova rota `POST /admin/albums/:album_id/album_photos/sort` → `Sites::Admin::AlbumPhotosController#sort` (valida permissão `edit`/`update`, escopada a `@album.album_photos`, persiste `position` em transação).
  - Drag-and-drop nativo HTML5 e botões rápidos (**Nome**, **Tamanho**, **Data**, **Resetar** para ordem original `id ASC`) com salvamento automático e feedback de status.

## 6. Correções Pontuais

- **Paginação AJAX de notícias (`front_news` / `news_list` na raiz do site):**
  - `paginate` e `pagination_page_url` em `app/helpers/application_helper.rb` passaram a respeitar `options[:comp_url]`, gerando `/components/:id?front_news:id=:page` em vez de `/?front_news:id=:page` (que retornava `406 Not Acceptable`).
  - `app/views/sites/components/show.js.erb` passou a chamar `render_component(@component, 'show')` (antes `'show.html'` gerava string vazia).
- **Menus (`/admin/menus`):** adicionado `overflow: hidden; clear: both;` em `.bulk-actions` para impedir que `"Itens selecionados..."` fique flutuando quando `height: 0`.
- **Papéis (`/admin/users/manage_roles`):** removidos estilos inline claros da lista de checkboxes de papéis, substituídos por `.enrole-panel`, `.enrole-heading` e `.roles-checkbox-list`.
