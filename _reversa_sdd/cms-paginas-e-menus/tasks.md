# CMS: Páginas, Menus, Repositório e Componentes, Tarefas de Implementação

## Pré-requisitos
- [ ] `nucleo-multissite` e `autenticacao-e-rbac` implementados
- [ ] ImageMagick e `file` instalados no ambiente (Paperclip)
- [ ] Elasticsearch opcional (`ELASTICSEARCH_URL`)

## Tarefas
- [ ] T-01, Migrar `Component#settings_map` e `Component.import` de `eval()` para JSON seguro
  - Origem no legado: `app/models/component.rb:28-64,107-110,134`
  - Critério de pronto: Todos os 24 componentes (16 core + 8 engines) carregam e salvam settings sem `eval`
  - Confiança: 🟢

- [ ] T-02, Aplicar whitelist em `sort_column`/`sort_direction` na busca SQL de `Page.get_pages_db`
  - Origem no legado: `app/models/page.rb:131-138`
  - Critério de pronto: Parâmetros de ordenação fora da whitelist caem no default seguro
  - Confiança: 🟢

- [ ] T-03, Remover definição duplicada de `Repository#as_json` e validar segurança de tipos MIME/extensões permitidas
  - Origem no legado: `app/models/repository.rb:56,94-100,163-172`
  - Critério de pronto: Único `as_json` ativo; política de MIME documentada e testada
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar CRUD de `Page`, `Trashable` (`recycle_bin`/`recover`/`empty_bin`), `should_be_own_files` e busca SQL modos 0/1/2
- [ ] TT-02, Testar cascata de `MenuItem#save_childrens` e reordenação `update_positions`
- [ ] TT-03, Testar promoção de filhos ao excluir `components_group` (`delete_children = false` vs `true`)

## Tarefas de Migração de Dados
- [ ] TM-01, Converter `components.settings` de Ruby Hash string para JSON (pendente Q-05)
- [ ] TM-02, Adicionar FKs faltantes em `pages`, `page_i18ns`, `skins`, `components`

## Ordem Sugerida
1. T-02 → T-03 → T-01 → TM-01/TM-02 → TT-01..TT-03

## Lacunas Pendentes (🔴)
- Q-05: Confirmar viabilidade de migrar `components.settings` de Ruby Hash string para JSON
