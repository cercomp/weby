# Backup e Importação de Portais, Tarefas de Implementação

## Pré-requisitos
- [ ] Acesso a S3 (`STORAGE_*`) ou disco local `public/up/`
- [ ] Remoção de `eval()` nos métodos `.import`

## Tarefas
- [ ] T-01, Substituir `Import::Application::CONVAR` por objeto `ImportContext` passado por parâmetro em todos os métodos `.import`
  - Origem no legado: `app/controllers/sites/admin/backups_controller.rb:74-108`, `app/controllers/application_controller.rb:540-547`
  - Critério de pronto: Duas importações concorrentes em sites distintos não compartilham estado
  - Confiança: 🟢

- [ ] T-02, Corrigir `Extension.import` para verificar unicidade no escopo do `site_id` alvo (e não global `unscoped.find_by_name`)
  - Origem no legado: `app/models/extension.rb:26`
  - Critério de pronto: Importação instala extensões corretas mesmo quando outros sites já as possuem
  - Confiança: 🟢

- [ ] T-03, Remover `eval()` em `Component.import` e envolver `import` em transação com tratamento de erro amigável
  - Origem no legado: `app/models/component.rb:28-64`, `app/controllers/sites/admin/backups_controller.rb:88-106`
  - Critério de pronto: Payload inválido falha com rollback limpo e mensagem de erro sem executar código arbitrário
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Teste round-trip: exportar JSON de um site e importar em outro validando URLs `/up/` e IDs remapeados
- [ ] TT-02, Teste de rejeição de arquivo malformado sem alterar dados do site destino

## Ordem Sugerida
1. T-01 → T-02 → T-03 → TT-01/TT-02

## Lacunas Pendentes (🔴)
Nenhuma lacuna aberta além de Q-05 (formato de `Component#settings`).
