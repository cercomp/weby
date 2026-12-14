# CMS: Páginas, Menus, Repositório e Componentes (`cms-paginas-e-menus`)

> Módulo de topo correspondente a `cms_pages_menus` (`granularity: hybrid`).

## Visão Geral
Implementa o núcleo editorial do CMS: páginas estáticas multilíngues (`Page` + `Weby::ContentI18n`), busca dual (Elasticsearch/PostgreSQL), menus hierárquicos (`Menu`/`MenuItem`), biblioteca de arquivos e recorte de imagens (`Repository` + Paperclip) e o motor composicional de 16 componentes de layout e 9 temas (`Component`, `lib/weby/themes`). 🟢

## Responsabilidades
- Criar, editar, clonar, publicar, enviar para lixeira (`Trashable`) e restaurar páginas com traduções `page_i18ns` e anexos `related_files`. 🟢
- Executar buscas de conteúdo via Searchkick/Elasticsearch quando `ELASTICSEARCH_URL` estiver definido, com fallback SQL (frase exata, AND, OR). 🟢
- Gerenciar árvores de navegação (`Menu`/`MenuItem`) com ordenação drag-and-drop (`nestedSortable`), cache por site e propagação em cascata para subitens. 🟢
- Gerenciar uploads e variantes de imagem no `Repository` (5 estilos Paperclip, unicidade por site, recorte via Cropper, lixeira). 🟢
- Compor layouts das skins com componentes aninháveis (`components_group`) e renderização dinâmica por tema. 🟢

## Regras de Negócio
- Páginas exigem título na tradução (`weby_content_i18n :title, :text, required: :title`) e só aceitam `related_files` pertencentes ao mesmo `site_id` (`app/models/page.rb:8,142-152`). 🟢
- Alterar `publish` ou `menu_id` em um `MenuItem` propaga automaticamente para todos os `children` (`app/models/menu_item.rb:96-107`). 🟢
- `Repository` valida unicidade de `archive_file_name` por `site_id` incluindo itens na lixeira (`Repository.unscoped`) e não valida MIME type (`do_not_validate_attachment_file_type`) (`app/models/repository.rb:56,126-136`). 🟢
- Excluir um `components_group` sem `delete_children` promove os componentes filhos para o `place_holder` do pai preservando posições (`app/models/component.rb:138-151`). 🟢
- Componentes pertencentes a uma extensão só ficam disponíveis (`component_is_available`) se a extensão estiver instalada no site (`application_controller.rb:454-461`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | CRUD completo de páginas multilíngues com slug, clonagem, lixeira e busca dual ES/DB | Must | Página publicada responde em `/p/:slug`, busca funciona com ou sem Elasticsearch |
| RF-02 | Gestão de menus hierárquicos com ordenação, propagação de status e cache 30 min | Must | Reordenar/despublicar item atualiza filhos e invalida cache via `touch` |
| RF-03 | Upload, variantes de imagem, crop, auto-incremento de nome e lixeira no `Repository` | Must | Upload gera 5 estilos (`o`, `t`, `i`, `l`, `m`) e bloqueia nome duplicado |
| RF-04 | Motor de componentes (`Component`) com agrupamento recursivo e 9 temas institucionais | Must | `@global_components` renderiza árvore de placeholders da skin ativa |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Performance | Cache de menus globais por 30 min com chave versionada por `site.updated_at` | `app/controllers/application_controller.rb:420` | 🟢 |
| Escalabilidade | Indexação full-text opcional em Elasticsearch (Searchkick) | `app/models/page.rb:4-6,103-129` | 🟢 |
| Segurança | Isolamento cross-tenant de anexos (`should_be_own_files`) | `app/models/page.rb:142-152` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado uma página com arquivo anexo pertencente a outro site
Quando o usuário tenta salvar a página
Então a validação falha com erro should_be_own_files

Dado um item de menu pai publicado com 2 filhos publicados
Quando o editor despublica o item pai
Então ambos os filhos têm publish atualizado para false automaticamente
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Páginas, Menus, Repositório e Componentes | Must | Núcleo funcional de todo portal institucional |
| Busca via Elasticsearch | Should | Possui fallback SQL funcional |
| Recorte de imagens (`crop`) | Could | Funcionalidade auxiliar de mídia |

## Casos de Uso Aninhados
- [gestao-de-paginas-e-busca/](./gestao-de-paginas-e-busca/requirements.md) — Ciclo editorial de páginas, I18n, lixeira e busca dual
- [menus-componentes-e-repositorio/](./menus-componentes-e-repositorio/requirements.md) — Menus hierárquicos, componentes recursivos e mídia Paperclip

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/models/page.rb` | `Page` | 🟢 |
| `app/models/menu.rb`, `menu_item.rb` | `Menu`, `MenuItem` | 🟢 |
| `app/models/repository.rb` | `Repository` | 🟢 |
| `app/models/component.rb` | `Component` | 🟢 |
| `lib/weby/content_i18n.rb`, `components.rb`, `themes.rb` | Infraestrutura CMS | 🟢 |
