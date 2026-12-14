# Provisionamento de Sites via API, Tarefas de Implementação

## Pré-requisitos
- [ ] `api-rest-v1` autenticado + `Weby::Themes` + `Weby::Rights`

## Tarefas
- [ ] T-01, Envolver `API::V1::SitesController#update` em transação e validar `managers` antes de destruir `local_admin`
  - Origem no legado: `app/controllers/api/v1/sites_controller.rb:30-49`
  - Critério de pronto: Falha em `site.update` faz rollback sem deixar o site órfão de administradores locais
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar `POST /api/v1/sites` (sucesso + rollback em tema/gestor inválido) e `PATCH` atômico de managers

## Ordem Sugerida
1. T-01 → TT-01

## Lacunas Pendentes (🔴)
- Q-03: Ver módulo pai `api-rest-v1`
