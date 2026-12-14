# Gestão de Páginas e Busca (`cms-paginas-e-menus/gestao-de-paginas-e-busca`)

> Caso de uso aninhado em `cms-paginas-e-menus/`.

## Visão Geral
Cobre criação, tradução (`weby_content_i18n`), clonagem (`new_or_clone`), publicação, lixeira (`Trashable`), rotas de slug (`/p/:slug` e redirect legado) e pesquisa dual (Searchkick/Elasticsearch ou PostgreSQL) de páginas estáticas. 🟢

## Responsabilidades
- Manter conteúdo multilíngue de páginas com validação de título obrigatório por idioma. 🟢
- Garantir isolamento de anexos (`related_files`) ao mesmo site. 🟢
- Fornecer pesquisa paginada suportando modos frase exata (`0`), AND (`1`) e OR (`2`). 🟢

## Regras de Negócio
- `Page` usa `Trashable` (soft-delete via `deleted_at`) com recuperação (`recover`) e expurgo (`purge`/`empty_bin`). 🟢
- `Page#real_updated_at` retorna a maior data entre `page.updated_at` e a última tradução `i18ns.updated_at` (`page.rb:76-79`). 🟢
- Somente páginas `published` são retornadas nas buscas públicas (`get_pages_es` / `get_pages_db`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Publicar, clonar e enviar páginas para a lixeira com restauração | Must | Página apagada vai para `recycle_bin` e volta ao estado anterior em `recover` |
| RF-02 | Pesquisar páginas publicadas usando Elasticsearch ou fallback SQL | Must | Retorna resultados filtrados por `site_id` e `publish: true` nos modos 0/1/2 |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Disponibilidade | Fallback automático para PostgreSQL se `ELASTICSEARCH_URL` ausente | `app/models/page.rb:4-6,105-109` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado uma página publicada "Regimento Interno" no site A
Quando um visitante pesquisa "Regimento Interno" com search_type=1
Então a página aparece nos resultados do site A e não aparece no site B

Dado uma página excluída logicamente (deleted_at preenchido)
Quando o editor executa PUT /admin/pages/:id/recover
Então deleted_at é limpo e a página volta a ser listada normalmente
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| CRUD + I18n + Lixeira de Páginas | Must | Fluxo editorial diário |
| Busca dual ES/SQL | Must | Descoberta de conteúdo nos portais |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/models/page.rb` | `Page`, `with_search`, `get_pages`, `new_or_clone` | 🟢 |
| `app/controllers/sites/pages_controller.rb`, `sites/admin/pages_controller.rb` | Controllers público e admin | 🟢 |
