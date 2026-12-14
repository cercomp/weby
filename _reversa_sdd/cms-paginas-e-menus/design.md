# CMS: Páginas, Menus, Repositório e Componentes, Design Técnico

## Interface

| Método | Caminho | Entrada | Saída | Status codes |
|--------|---------|---------|-------|--------------|
| GET | `/p/:id`, `/pages`, `/search`, `/map` | `id`/`slug`, `search`, `search_type`, `page` | HTML / JSON | 200, 404 |
| CRUD | `/admin/pages` (+ `toggle`, `recover`, `recycle_bin`, `empty_bin`) | `page` + `i18ns_attributes` | HTML / JS | 200, 302, 403 |
| CRUD | `/admin/menus`, `/admin/menus/:menu_id/menu_items` (+ `change_order`, `change_menu`) | `menu_item` + posições | HTML / JS | 200, 302, 403 |
| CRUD | `/admin/repositories` (+ `crop`, `recover`, `recycle_bin`) | multipart `archive`, `x/y/w/h` | HTML / JSON | 200, 302, 403 |
| CRUD | `/admin/skins/:skin_id/components` (+ `toggle`, `clone`, `sort`) | `component`, `place_holder`, `settings` | HTML / JS | 200, 302, 403 |

## Fluxo Principal
1. **Páginas:** `weby_content_i18n` cria `page_i18ns`; `HasSlug` gera slug; `Page.get_pages` roteia para `get_pages_es` (Searchkick) ou `get_pages_db` (SQL `with_search`). 🟢
2. **Menus:** `MenuItem` salva traduções `menu_item_i18ns`, faz `touch` no `Menu` e propaga `publish`/`menu_id` aos filhos; `set_global_vars` lê menus do cache Redis (30 min). 🟢
3. **Repositório:** Paperclip processa imagens via ImageMagick em 5 estilos (`o`, `t`, `i`, `l`, `m`) gravando em S3 (`up/:site_id/:style/:basename.:extension`) ou `public/up/`. 🟢
4. **Componentes:** `Component#specialize` instancia subclasse específica via `Weby::Components.factory(self)` a partir de `lib/weby/components/*` ou `vendor/engines/*/lib/weby/components/*`. 🟢

## Fluxos Alternativos
- **Rota legada `/pages/:id-:title`:** `sites/pages#redirect` preserva compatibilidade de URLs antigas. 🟢
- **Arquivo não-imagem no `Repository`:** `before_post_process :image?` pula conversão ImageMagick para PDFs, SVGs e documentos. 🟢

## Dependências
- `paperclip` (fork `leo-souza/paperclip`), `searchkick`/`elasticsearch`, `acts-as-taggable-on`, `kaminari`, `tinymce`, `cropper-rails`, `select2`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Filhos de `components_group` armazenam `parent.id.to_s` na coluna `place_holder` | `app/models/component.rb:87-103`, `application_controller.rb:432-440` | 🟢 |
| Configurações de componente serializadas como Ruby Hash string (`eval(settings)`) | `app/models/component.rb:107-110,134` | 🟢 |
| `Repository` desabilita validação de tipo MIME do Paperclip para aceitar qualquer anexo institucional | `app/models/repository.rb:56` | 🟢 |

## Estado Interno
- Cache `@global_menus` (`site:<id>:global_menus:<updated_at>`, TTL 30m). 🟢
- `components.settings` em coluna `text`. 🟢

## Observabilidade
- `record_activity` audita CRUD de páginas, menus, componentes e uploads (`note: 'uploaded_file'` usado como fallback de `Repository#uploader_user`). 🟢

## Riscos e Lacunas
- 🔴 `Component#settings_map` e `Component.import` usam `eval()` (DT-01 / Q-05).
- 🟢 `Page.get_pages_db:136` concatena `params[:sort_column] + ' ' + params[:sort_direction]` em `.order(...)` (DT-03).
- 🟢 `Repository` aceita qualquer MIME type (`do_not_validate_attachment_file_type`), elevando risco caso arquivos executáveis/HTML sejam servidos no mesmo domínio sem `Content-Disposition` ou domínio S3 separado.
- 🟡 `Repository` possui dois métodos `def as_json` definidos no mesmo arquivo (`repository.rb:94` sobrescrito por `repository.rb:163`).
