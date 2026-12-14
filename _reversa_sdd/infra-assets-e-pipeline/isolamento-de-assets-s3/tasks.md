# Isolamento de Assets S3, Tarefas de Implementação

## Pré-requisitos
- [ ] Variáveis configuradas separadamente nos environments `develop` e `master` do GitLab CI

## Tarefas
- [ ] T-01, Manter cobertura RSpec de `Weby::Assets.asset_host_for` protegendo todos os ramos de precedência
  - Origem no legado: `lib/weby/assets.rb:3-39`
  - Critério de pronto: Spec cobre `ASSETS_LOCAL`, `STORAGE_*_ASSETS`, `STORAGE_*_ALBUM`, AWS e Ceph
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Validar no ambiente `develop` que `STORAGE_BUCKET_ASSETS` distinto (ou `ASSETS_LOCAL=true`) não altera arquivos em `STORAGE_BUCKET` de produção após rodar `precompile` → `attach-assets` → `deploy`

## Ordem Sugerida
1. T-01 → TT-01

## Lacunas Pendentes (🔴)
Nenhuma lacuna aberta.
