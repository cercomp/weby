# Infraestrutura, Assets e Pipeline CI/CD, Design Técnico

## Interface

| Variável ENV | Escopo | Default / Fallback | Finalidade |
|--------------|--------|--------------------|------------|
| `STORAGE_{HOST,BUCKET,ACCESS_KEY,ACCESS_SECRET,REGION}` | Uploads Paperclip | `region: us-east-1` | Bucket principal de `/up/*` |
| `STORAGE_*_ALBUM` | Galeria de Álbuns | Fallback `STORAGE_*` | Bucket dedicado para fotos e cache ZIP |
| `STORAGE_*_ASSETS` | Assets Estáticos | Fallback `STORAGE_*` | Bucket dedicado para `AssetSync` e `asset_host` |
| `ASSETS_LOCAL` | Build & Runtime | `"false"` | Quando `"true"`, desliga `AssetSync` e serve `/assets` do container |
| `ASSETS_MANUAL_SYNC` | Precompile | `"false"` | Quando `"true"`, desliga sync automático no `assets:precompile` |
| `REDIS_URL` | Runtime / Worker | `redis://redis:6379/0` | Cache store, Sidekiq, views buffer e locks |
| `ELASTICSEARCH_URL` | Runtime | `nil` (fallback SQL) | Habilita Searchkick |
| `PUMA_SSL_ENABLED` | Container `weby` | `"false"` | Gera cert RSA-2048 self-signed no `entrypoint.sh` |

## Fluxo Principal
1. **CI Build:** `base` (Kaniko `docker/Dockerfile`) → `precompile` (`rake assets:precompile` + `assets:clean`; se `ASSETS_LOCAL != true`, faz `assets:clobber` preservando apenas `.sprockets-manifest-*.json`) → `attach-assets` (Kaniko `docker/Dockerfile-gitlab`) → `deploy` (webhook). 🟢
2. **Runtime Boot:** `entrypoint.sh` gera certificado TLS se habilitado → inicia `puma` (container `weby`) ou `sidekiq -C config/sidekiq.yml` (container `worker`). 🟢
3. **Asset Host Resolution:** `Weby::Assets.asset_host_for(source, request)` inspeciona prefixo `/up/<site>/albums/<id>` → `/up/` → `/assets/` (respeitando `ASSETS_LOCAL` e `STORAGE_*_ASSETS`). 🟢

## Fluxos Alternativos
- **Sem `STORAGE_HOST` / `STORAGE_HOST_ASSETS`:** cai para configuração legada `Weby::Settings::AssetHost` no banco (`lib/weby/assets.rb:23-30`). 🟢
- **Mudança de `STORAGE_BUCKET_ASSETS`:** exige reexecutar os jobs `precompile` → `attach-assets` → `deploy` no GitLab CI (o job `base` não precisa rodar). 🟢

## Dependências
- Kaniko `v1.23.2-debug`, `ruby:3.3.14-slim-bookworm`, `redis:7-alpine`, `postgres:17-alpine`, `sysadmin/ci-cd` webhook template, `asset_sync`, `fog-aws`, `aws-sdk-s3`. 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Separação `base` + `precompile` + `attach-assets` via Kaniko | `.gitlab-ci.yml:21-117` | 🟢 |
| Shims Rails 8 isolados em 4 initializers + patch `CHECKS` no `paperclip.rb` | `config/initializers/*compat*.rb`, `paperclip.rb:20-29` | 🟢 |
| Gems `rails-assets-*` vendorizadas localmente em `vendor/gems/` | `Gemfile:84-87` | 🟢 |

## Estado Interno
- Volumes Docker: `redis_data` (Redis AOF) e `weby_ssl` (certificados Puma). 🟢

## Observabilidade
- `RAILS_LOG_TO_STDOUT=true` com `log_tags = [:request_id]`, `log/error.log` → `/dev/stderr`, Rollbar em produção e healthchecks Docker. 🟢

## Riscos e Lacunas
- 🟡 `config.load_defaults 5.0` permanece em `config/application.rb:12` mesmo rodando Rails 8.1.4.1 (DT-07).
- 🟡 Dupla declaração `jquery-rails` + `rails-assets-jquery` no `Gemfile` e uso de Sprockets 3.7.2 + Paperclip fork git.
