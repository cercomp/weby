# Visualizações por Foto e Lightbox, Tarefas de Implementação

## Pré-requisitos
- [ ] `ViewsSyncService` + `SyncViewsJob` ativos

## Tarefas
- [ ] T-01, Definir `default: 0` em `album_photos.view_count`, `albums.view_count` e `pages.view_count` em migration futura
  - Origem no legado: `db/schema.rb:89,117,403`
  - Critério de pronto: Novos registros nascem com `view_count = 0` sem depender de `COALESCE`
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar `POST register_view` com Redis ativo, com fallback sem Redis e com bot (403)
- [ ] TT-02, Testar consistência de `ViewsSyncService.sync_all!` sob incrementos concorrentes

## Ordem Sugerida
1. TT-01/TT-02 → T-01

## Lacunas Pendentes (🔴)
Nenhuma lacuna aberta.
