# Matriz de Permissões (RBAC/ACL) — Weby

> Gerado pelo **Detetive** (Reversa v1.3.6) em `2026-12-08` (re-extração consolidada)
> Fontes: `app/controllers/application_controller.rb`, `lib/weby/rights.rb`, `lib/weby/config/rights.yml`, `lib/weby/config/roles.yml`, `vendor/engines/*/lib/weby/config/rights.yml` — 🟢 CONFIRMADO

---

## 1. Hierarquia de Autoridade

| Nível | Identificador no Sistema | Escopo | Regras Especiais |
|-------|--------------------------|--------|------------------|
| **1. Superadmin Global** | `user.is_admin == true` | Toda a plataforma (`/admin` global + todos os sites) | Ignora `restrict_theme` e `maintenance_mode`. Único perfil com acesso a `/admin/{settings,apps,groupings,notifications,sites,users}` globais. |
| **2. Admin Local do Site** | `Role(site_id: X, permissions: 'Admin')` | Site `X` (e subsites onde tenha papel) | Acesso total ao admin do site `X`, **exceto `skins`** quando `site.restrict_theme == true`. |
| **3. Papel Global Customizado** | `Role(site_id: nil, permissions: Hash)` | Todos os sites | Soma-se aos papéis locais do site (`site_id IS NULL OR site_id = @site.id`). |
| **4. Papel Local Customizado** | `Role(site_id: X, permissions: Hash)` | Apenas site `X` | Permissões expandidas via `Weby::Rights.actions(controller, right)`. Seed padrão cria 4 papéis: `Gestor`, `Gerente`, `Editor-Chefe`, `Redator`. |
| **5. Visitante / Anônimo** | `current_user == nil` | Rotas públicas | Somente leitura de sites `active` e conteúdos publicados (`publish: true` / `status: published`). |
| **6. Aplicação Externa (API v1)** | `App(code, api_token)` | `/api/v1/*` | Autenticada por `weby-api-token` + `weby-app-code` (⚠️ sem checagem de `active` nem escopo granular por endpoint). |

---

## 2. Matriz de Permissões por Papel Padrão (`roles.yml` + `rights.yml`)

Legenda: **Tudo** = todas as ações do controller | **R** = listar/ver (`index`/`show`) | **C** = criar (`new`/`create`) | **U** = editar/toggle (`edit`/`update`) | **D** = excluir (`destroy`/`destroy_many`) | **P** = lixeira (`purge`/`recover`) | **S** = ordenar/compartilhar (`sort`/`share`) | **—** = sem acesso.

| Recurso / Controller | Origem | Superadmin | Admin Local | Gestor | Gerente | Editor-Chefe | Redator | Anônimo |
|----------------------|--------|------------|-------------|--------|---------|--------------|---------|---------|
| **Admin Global** (`settings`, `apps`, `sites`, `groupings`, `notifications`) | Core | Tudo | — | — | — | — | — | — |
| **`sites`** (config do site) | Core | Tudo | Tudo | — | — | — | — | Público (`show`/`index`) |
| **`skins`** (temas/layout) | Core | Tudo | Tudo* (*bloqueado se `restrict_theme`) | — | — | — | — | — |
| **`roles`** (papéis do site) | Core | Tudo | Tudo | — | — | — | — | — |
| **`users`** (papéis no site) | Core | Tudo | Tudo | `manage_roles`, `change_roles` | — | — | — | — |
| **`extensions`** (ativar módulos) | Core | Tudo | Tudo | `index`, `new`, `destroy` | — | — | — | — |
| **`backups`** (export/import) | Core | Tudo | Tudo | — | — | — | — | — |
| **`activity_records`** | Core | Tudo | Tudo | `index` | `index` | — | — | — |
| **`statistics`** | Core | Tudo | Tudo | `index` | `index` | `index` | — | — |
| **`pages`** | Core | Tudo | Tudo | R, C, U, D, P | R, C, U, D, P | R, C, U, D, `recover` | R, C, U, D, `recover` | Público (`published`) |
| **`repositories`** | Core | Tudo | Tudo | R, C, U, `crop`, D, P | R, C, U, `crop`, D, P | R, C, U, `crop`, D, `recover` | R, C, `crop` | Arquivos públicos |
| **`menus`** | Core | Tudo | Tudo | R, C, U, D | R, C, U, D | R, C, U, D | R, C, U | Público |
| **`menu_items`** | Core | Tudo | Tudo | R, C, U, D, `change_position` | R, C, U, D, `change_position` | R, C, U, `change_position` | R | Público |
| **`components`** | Core | Tudo | Tudo | R, C, U | R, C, U | R, C | — | Renderizado |
| **`styles`** | Core | Tudo | Tudo | R, C, U, D, `follow`, `copy`, `sort` | R, C, U, D, `follow`, `copy`, `sort` | R, C, U, D, `follow`, `copy`, `sort` | — | CSS público |
| **`albums` / `album_tags` / `album_photos`** | Core (`gallery`) | Tudo | Tudo | R, C, U, D | R, C, U, D | — | — | Público (`published`) |
| **`news`** | Engine `journal` | Tudo | Tudo | R, C, U, D, P, S, `newsletter` | R, C, U, D, P, S, `newsletter` | R, C, U, D, `recover`, S, `newsletter` | R, C, U, D, `recover`, S, `newsletter` | Público (`published`) |
| **`newsletters`** | Engine `journal` | Tudo | Tudo | `index`, `destroy` | `index`, `destroy` | `index` | `index` | Inscrição pública |
| **`events`** | Engine `calendar` | Tudo | Tudo | R, C, U, D, P | R, C, U, D, P | R, C, U, D, P | R, C, U | Público |
| **`banners`** | Engine `sticker` | Tudo | Tudo | R, C, U, D, S | R, C, U, D, S | R, C, U, D, S | — | Público / JSON |
| **`groups` / `messages`** | Engine `feedback` | Tudo | Tudo | R, C, U, D | R, C, U, D | R, C, U (`messages`), R, C (`groups`) | R, C, U (`groups`), R, C (`messages`) | Envio público (+Captcha) |

---

## 3. Pontos de Atenção de Segurança em Permissões

1. 🟢 **`Role#permissions_hash` protegido sem `eval()` (remediado em `001`):** `roles.permissions` mantém o sentinela `'Admin'` para administradores locais, grava demais papéis em JSON canônico e lê formatos novos e legados via `Weby::SafeHashSerializer` (parser AST `Ripper.sexp`), eliminando o risco de RCE em `Role#permissions_hash`, `RolesController` e `Weby::Rights.seed_roles`.
2. 🟢 **Isolamento de `backups`:** apenas Superadmin e Admin Local têm acesso (não consta no `rights.yml`, logo papéis customizados nunca recebem permissão para backup/import).
3. 🟢 **Escopo de álbuns privados:** `Sites::AlbumsController#ensure_album_visible!` libera álbum não publicado apenas para `@album.user == current_user` (não inclui explicitamente `current_user&.is_admin?`, diferentemente de `Sites::AlbumPhotosController#find_visible_album_photo` que inclui `is_admin?`). 🟡 Inconsistência menor entre os dois controllers.
4. 🟢 **API v1 sem ACL por recurso:** todo `App` com token válido pode criar, atualizar e destruir qualquer `Site`, inclusive sobrescrevendo `managers` e destruindo sites via `unscoped_destroy!`.
