# API REST v1, Tarefas de Implementação

## Pré-requisitos
- [ ] Tabela `apps` com `api_token` e `code`
- [ ] Rswag configurado em `/api-docs`

## Tarefas
- [ ] T-01, Adicionar validação `active: true` em `API::V1::BaseController#authenticate_app` após validação com consumidores (Q-03)
  - Origem no legado: `app/controllers/api/v1/base_controller.rb:24-29`
  - Critério de pronto: Apps com `active: false` recebem HTTP 401
  - Confiança: 🔴

- [ ] T-02, Deprecar recebimento de `weby_api_token` via query string, aceitando preferencialmente headers HTTP, e registrar auditoria de ações destrutivas da API
  - Origem no legado: `app/controllers/api/v1/base_controller.rb:25-26`, `app/controllers/api/v1/sites_controller.rb:51-61`
  - Critério de pronto: Tokens não aparecem em URLs/logs e exclusão de site gera log estruturado com `app.code`
  - Confiança: 🟡

- [ ] T-03, Manter `swagger/v1/swagger.yaml` sincronizado com respostas `401`, `403`, `404` e `GET /api/v1`
  - Origem no legado: `swagger/v1/swagger.yaml`, `spec/requests/api/v1/`
  - Critério de pronto: Spec OpenAPI reflete 100% dos endpoints e códigos de erro reais
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Executar suíte `spec/requests/api/v1/*` cobrindo autenticação, criação/atualização/exclusão de sites e respostas de erro

## Ordem Sugerida
1. T-03 → TT-01 → T-01 (após Q-03) → T-02

## Lacunas Pendentes (🔴)
- Q-03: Confirmar sistemas consumidores da API v1 e impacto de enforçar `apps.active == true`
