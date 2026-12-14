# Núcleo Multi-Site, Tarefas de Implementação

## Pré-requisitos
- [ ] PostgreSQL configurado com tabelas `sites`, `skins`, `styles`, `locales`, `groupings`, `settings`, `activity_records`, `notifications`
- [ ] Redis e Sidekiq configurados (`REDIS_URL`) para cache e `SyncViewsJob`
- [ ] Variáveis `STORAGE_*` documentadas para backup S3

## Tarefas

- [ ] T-01, Implementar resolução de tenant (`Weby::Subdomain`, `Weby::GlobalDomain`, `ApplicationController#current_site`) sem estado compartilhado de classe entre threads
  - Origem no legado: `lib/weby/subdomain.rb:1-67`, `app/controllers/application_controller.rb:70-81,262-265`
  - Critério de pronto: Subdomínios de 1 e 2 níveis, domínios externos e `*.localhost` resolvem o `Site` ativo corretamente; inativos retornam 404
  - Confiança: 🟢

- [ ] T-02, Implementar gestão de `Site`, `Skin`, `Style` (incluindo seguimento e cópia para seguidores no `before_destroy`) substituindo `eval(variables)` por JSON seguro
  - Origem no legado: `app/models/site.rb:44-209`, `app/models/skin.rb:64-116`, `app/models/style.rb:38-94`
  - Critério de pronto: CRUD completo, bloqueio de auto-seguimento e cópia automática em exclusão de site; zero chamadas `eval`
  - Confiança: 🟢

- [ ] T-03, Implementar auditoria `ActivityRecord.extract_changes` com armazenamento JSONB e filtro `IGNORED_ATTRIBUTES`
  - Origem no legado: `app/models/activity_record.rb:68-153`, `app/controllers/application_controller.rb:491-511`
  - Critério de pronto: Alterações em models, `i18ns` e tabelas join gravam diffs legíveis sem expor senhas ou tokens
  - Confiança: 🟢

- [ ] T-04, Implementar `Weby::ViewsSyncService` + `SyncViewsJob` + `ApplicationController#count_view` com fallback PostgreSQL
  - Origem no legado: `lib/weby/views_sync_service.rb:1-96`, `app/controllers/application_controller.rb:204-248`
  - Critério de pronto: Incrementos em Redis somam corretamente com BD em tempo real e flush a cada 5 min não perde contagens concorrentes
  - Confiança: 🟢

- [ ] T-05, Proteger `count_click` com whitelist explícita de models e isolar contexto de importação do `BackupsController` (removendo `Import::Application::CONVAR` global)
  - Origem no legado: `app/controllers/application_controller.rb:251-259`, `app/controllers/sites/admin/backups_controller.rb:13-134`
  - Critério de pronto: `count_click` rejeita models não listados; importações simultâneas não colidem IDs
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Teste de resolução multi-tenant (site raiz, subsite, domínio externo, `localhost`, site inativo → 404)
- [ ] TT-02, Teste de erro de validação de `Site` sem locales e de `Style` tentando seguir a si mesmo
- [ ] TT-03, Teste de `ViewsSyncService.sync_all!` com incrementos concorrentes e fallback sem Redis
- [ ] TT-04, Teste de `ActivityRecord.extract_changes` validando omissão de campos sensíveis

## Tarefas de Migração de Dados
- [ ] TM-01, Converter valores existentes em `skins.variables` de Ruby Hash string para JSON válido (pendente confirmação Q-05)

## Ordem Sugerida
1. T-01 (resolução de tenant é pré-requisito para todos os demais módulos)
2. T-02 e T-03 (base de configuração e auditoria)
3. T-04 e T-05 (observabilidade, contadores e hardening)

## Lacunas Pendentes (🔴)
- Q-02: Confirmar descontinuação definitiva da tabela `views` / estatísticas detalhadas
- Q-05: Confirmar se algum sistema externo lê `skins.variables` no formato Ruby Hash
