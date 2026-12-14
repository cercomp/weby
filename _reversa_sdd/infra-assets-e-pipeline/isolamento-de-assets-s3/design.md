# Isolamento de Assets S3, Design Técnico

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `Weby::Assets.asset_host_for` | `(source, request)` | `String \| nil` | Resolve host de mídia vs assets |
| `Weby::Assets.s3_host_for` | `(host, bucket)` | `String` | AWS virtual-host vs Ceph path-style |

## Fluxo Principal
1. No `precompile` do CI, `production.rb` verifica `ENV['ASSETS_LOCAL'] == 'true'`: desliga `AssetSync` (`enabled = false`, `run_on_precompile = false`); o script CI pula `rake assets:clobber` preservando `public/assets/`. 🟢
2. Se `ASSETS_LOCAL != 'true'`, `AssetSync` sincroniza para `STORAGE_BUCKET_ASSETS` (ou fallback `STORAGE_BUCKET`) e o script CI executa `assets:clobber` mantendo apenas `.sprockets-manifest-*.json`. 🟢
3. Em runtime, `action_controller.asset_host` e `action_mailer.asset_host` chamam `Weby::Assets.asset_host_for`. 🟢

## Fluxos Alternativos
- **`ASSETS_MANUAL_SYNC=true`:** desliga sync automático durante `rake assets:precompile` sem desabilitar `AssetSync` manual. 🟢

## Dependências
- `asset_sync`, `fog-aws`, `sprockets`, GitLab CI. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Fallback transparente de `STORAGE_*_ASSETS` para `STORAGE_*` mantendo zero impacto na produção existente | `config/environments/production.rb:91-106`, `lib/weby/assets.rb:17-18` | 🟢 |

## Estado Interno
- Stateless; controlado integralmente por variáveis de ambiente no CI e runtime. 🟢

## Observabilidade
- Logs do job `precompile` (`bundle exec rake assets:precompile --trace`). 🟢

## Riscos e Lacunas
- Nenhuma lacuna aberta. 🟢
