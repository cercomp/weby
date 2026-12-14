# Menus, Componentes e Repositório, Design Técnico

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `MenuItem#update_positions` | `(positions: Hash)` | `void` | Atualiza `position` e `parent_id` em lote |
| `Repository#increment_filename` | `()` | `String` | Adiciona sufixo `-N` até encontrar nome livre |
| `Component#specialize` | `()` | `Component` subclass | Via `Weby::Components.factory(self)` |

## Fluxo Principal
1. `MenuItem` recebe árvore serializada do `nestedSortable`, agrupa por pai (`positions_by_parent`) e atualiza `position`/`parent_id`. 🟢
2. `Repository` normaliza o nome do arquivo (`CGI.unescape`), valida unicidade com `unscoped`, e executa Paperclip (S3 em produção, `public/up/` em dev). 🟢
3. `ApplicationController#set_global_vars` monta árvore `@global_components` recursivamente para cada placeholder do tema ativo. 🟢

## Fluxos Alternativos
- **SVG no `Repository`:** `image?` retorna `false` para SVG (`!archive_content_type.include?('svg')`), evitando falha do ImageMagick. 🟢

## Dependências
- Paperclip + ImageMagick + `cropper-rails`, `nestedSortable` JS, `Weby::Components`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Interpolação Paperclip `:site_id` customizada em initializer | `config/initializers/paperclip.rb:1-7` | 🟢 |

## Estado Interno
- Posição sequencial em `menu_items.position` e `components.position`. 🟢

## Observabilidade
- `record_activity` + fallback `Repository#uploader_user` consultando `ActivityRecord(note: 'uploaded_file')`. 🟢

## Riscos e Lacunas
- 🟢 `Repository#as_json` duplicado (`repository.rb:94` vs `163`).
- 🔴 `Component#settings_map` usa `eval()` (DT-01 / Q-05).
