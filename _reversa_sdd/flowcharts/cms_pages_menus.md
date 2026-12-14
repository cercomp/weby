# Fluxograma — Módulo `cms_pages_menus`

> Gerado pelo **Arqueólogo** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

## Fluxo de Gestão de Páginas, Busca Dual e Renderização de Componentes

```mermaid
flowchart TD
    Edit["Admin cria/edita Page (com i18ns + related_files)"] --> Val{"Validações: own_files?, título i18n, slug"}
    Val -->|Inválido| Err["Retorna erros de validação"]
    Val -->|Válido| Save["Salva Page + page_i18ns + posts_repositories"]
    Save --> Audit["record_activity extrai diffs (model + i18ns) em JSONB"]
    Save --> Reindex{"ELASTICSEARCH_URL presente?"}
    Reindex -->|Sim| ESIdx["Searchkick reindex Page"]
    Reindex -->|Não| PubCheck["Conteúdo disponível no PostgreSQL"]

    Search["Visitante acessa /pages ou /search"] --> UseES{"ELASTICSEARCH_URL presente?"}
    UseES -->|Sim| QueryES["Page.get_pages_es (Searchkick filter site_id + publish)"]
    UseES -->|Não| QueryDB["Page.get_pages_db (with_search SQL modos 0/1/2 + order)"]
    QueryES --> Render["Renderiza layout do tema ativo + @global_components"]
    QueryDB --> Render

    Del["Admin move página para lixeira"] --> Trash["Trashable seta deleted_at"]
    Trash --> Choice{"Ação na recycle_bin"}
    Choice -->|recover| Restore["Limpa deleted_at"]
    Choice -->|purge / empty_bin| Purge["Exclusão permanente"]
```
