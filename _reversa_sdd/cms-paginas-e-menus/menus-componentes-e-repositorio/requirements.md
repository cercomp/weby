# Menus, Componentes e Repositório (`cms-paginas-e-menus/menus-componentes-e-repositorio`)

> Caso de uso aninhado em `cms-paginas-e-menus/`.

## Visão Geral
Engloba a navegação estruturada (`Menu`/`MenuItem`), a composição de blocos visuais (`Component` + `components_group`) e a biblioteca de mídia (`Repository` + Paperclip) utilizada por páginas, notícias, eventos, banners e banners de topo. 🟢

## Responsabilidades
- Manter menus hierárquicos multilíngues com drag-and-drop e destinos polimórficos ou URLs externas. 🟢
- Gerenciar componentes ordenáveis e agrupáveis por `place_holder` na skin ativa. 🟢
- Receber uploads, gerar 5 estilos de imagem, suportar recorte (`crop`) e proteger nomes únicos por site com lixeira. 🟢

## Regras de Negócio
- `MenuItem` valida `html_class` com `/\A[A-Za-z0-9_\-]*\z/` e propaga `publish`/`menu_id` aos filhos (`menu_item.rb:12,96-107`). 🟢
- `Repository` exige `description` e anexo presente na criação; bloqueia nome duplicado mesmo na lixeira (`repository.rb:42,52,126-136`). 🟢
- `Component#handle_children` promove filhos ao placeholder pai quando `delete_children` é falso (`component.rb:138-151`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Reordenar e mover itens de menu entre pais/menus mantendo posições consistentes | Must | `MenuItem#update_positions` atualiza `parent_id` e `position` 1..N |
| RF-02 | Fazer upload no `Repository` com geração automática de thumbnails (`t`, `i`, `l`, `m`, `o`) e `crop` | Must | Imagens geram 5 variantes; PDFs/SVGs pulam conversão ImageMagick |
| RF-03 | Ordenar, clonar, publicar e agrupar componentes na skin | Must | `Component.update_positions` e `components_group` refletem no front-end |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Performance | Cache de `@global_menus` por 30 min invalidado via `touch: true` | `app/models/menu_item.rb:5`, `application_controller.rb:420` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um arquivo "edital.pdf" presente na lixeira do site A
Quando um editor tenta enviar outro arquivo chamado "edital.pdf" no site A
Então a validação falha com erro file_already_exists_trash

Dado um components_group contendo 2 componentes filhos
Quando o grupo é excluído sem marcar delete_children
Então os 2 componentes filhos são movidos para o place_holder do pai na posição do grupo
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Menus, Componentes e Repositório | Must | Essenciais para montagem e mídia de todos os portais |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/models/menu_item.rb` | `MenuItem` | 🟢 |
| `app/models/repository.rb` | `Repository` | 🟢 |
| `app/models/component.rb` | `Component` | 🟢 |
