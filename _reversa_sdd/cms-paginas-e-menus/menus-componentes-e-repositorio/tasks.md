# Menus, Componentes e Repositório, Tarefas de Implementação

## Pré-requisitos
- [ ] Tabelas `menus`, `menu_items`, `menu_item_i18ns`, `repositories`, `components`

## Tarefas
- [ ] T-01, Consolidar `Repository#as_json` removendo a primeira definição morta
  - Origem no legado: `app/models/repository.rb:91-100,163-172`
  - Critério de pronto: Apenas uma definição de `as_json` mantendo todos os campos esperados pelo frontend
  - Confiança: 🟢

- [ ] T-02, Eliminar `eval()` em `Component#settings_map`
  - Origem no legado: `app/models/component.rb:107-110`
  - Critério de pronto: Desserialização segura via JSON
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar `MenuItem#update_positions`, `Repository#unique_archive_file_name` (lixeira) e `Component#handle_children`

## Ordem Sugerida
1. T-01 → T-02 → TT-01

## Lacunas Pendentes (🔴)
- Q-05: Formato de `components.settings`
