# Infraestrutura, Assets e Pipeline CI/CD (`infra-assets-e-pipeline`)

> Módulo de topo correspondente a `infra_assets_pipeline` (`granularity: hybrid`).

## Visão Geral
Cobre o runtime de produção/homologação e desenvolvimento do Weby: inicialização Rails 8.1/Ruby 3.3 com shims de compatibilidade, isolamento de storage S3 em 3 escopos (`STORAGE_*`, `STORAGE_*_ALBUM`, `STORAGE_*_ASSETS`/`ASSETS_LOCAL`), cache Redis, worker Sidekiq, containers Docker/Compose (com TLS opcional no Puma) e pipeline GitLab CI Zero-Trust com Kaniko. 🟢

## Responsabilidades
- Configurar Paperclip, `AssetSync` e `Weby::Assets.asset_host_for` separando uploads gerais, álbuns e assets estáticos. 🟢
- Configurar cache Redis (`:redis_cache_store` com timeouts e fallback), ActiveJob (`:sidekiq` vs `:async`) e `Weby.redis`. 🟢
- Construir imagens Docker multi-stage com Bootsnap pré-compilado (`docker/Dockerfile`) e embutir/sincronizar assets no CI (`.gitlab-ci.yml`). 🟢
- Inicializar Puma com certificado TLS self-signed automático quando `PUMA_SSL_ENABLED=true` (`docker/entrypoint.sh`). 🟢

## Regras de Negócio
- `ASSETS_LOCAL=true` desabilita `AssetSync`, habilita `config.public_file_server.enabled`, preserva `public/assets/` na imagem CI e faz `Weby::Assets.asset_host_for` retornar `nil` para `/assets/*`, mantendo URLs S3 para `/up/*` (`production.rb:28,94-98`, `assets.rb:13-15`, `.gitlab-ci.yml:74-78`). 🟢
- Quando `ASSETS_LOCAL != true`, assets usam `STORAGE_*_ASSETS` (fallback `STORAGE_*`) tanto no `AssetSync` quanto em runtime (`production.rb:91-113`, `assets.rb:17-21`). 🟢
- Hosts contendo `"aws"` usam virtual-host style (`//bucket.host`); demais hosts (Ceph/MinIO) usam path-style (`//host/bucket`, `force_path_style: true`) (`assets.rb:33-39`, `production.rb:67,83-87`). 🟢
- Sem `REDIS_URL`, o cache degrada para `:file_store` (`tmp/cache`) e ActiveJob para `:async` (`production.rb:119-135`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Rotear URLs de mídia e assets entre 3 escopos S3 ou modo `ASSETS_LOCAL=true` | Must | Homologação lê `/up/*` do S3 de produção sem sobrescrever `/assets/*` |
| RF-02 | Executar pipeline CI/CD em 3 estágios (`build` Kaniko → `precompile`/`attach-assets` → `deploy` webhook) | Must | Imagem final contém Bootsnap + manifesto ou `public/assets/` completo conforme `ASSETS_LOCAL` |
| RF-03 | Operar stack Docker (`weby` Puma + `worker` Sidekiq + `redis` 7) com healthchecks e TLS opcional | Must | Containers sobem saudáveis; `PUMA_SSL_ENABLED=true` gera cert atômico com `.ssl.lock` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Build Kaniko Zero-Trust (sem dind, sem socket Docker no host) | `.gitlab-ci.yml:19-46` | 🟢 |
| Performance | Bootsnap pré-compilado na imagem + Redis cache timeouts (2s connect / 1s read/write) | `docker/Dockerfile:57`, `config/environments/production.rb:122-125` | 🟢 |
| Disponibilidade | Healthchecks dedicados para Puma (TCP/TLS) e Sidekiq (`/proc/*/cmdline`) | `docker/docker-compose.yml:48-61,71-82` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um ambiente de homologação com STORAGE_BUCKET=weby (produção) e ASSETS_LOCAL=true
Quando o pipeline executa o estágio precompile + attach-assets
Então AssetSync não envia nada ao bucket weby, public/assets é empacotado na imagem e uploads /up/* continuam apontando para o S3

Dado PUMA_SSL_ENABLED=true na inicialização de múltiplos workers
Quando docker/entrypoint.sh executa
Então um lock exclusivo em .ssl.lock garante geração única e atômica de server.crt/server.key
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Isolamento de storage (`ASSETS_LOCAL` / `STORAGE_*_ASSETS`) e Pipeline Kaniko | Must | Protege produção e viabiliza deploys contínuos |
| Stack Docker Compose (`weby` + `worker` + `redis`) | Must | Topologia oficial de execução |
| Shims de compatibilidade Rails 8 | Should | Temporários até aposentadoria do Paperclip/Sprockets |

## Casos de Uso Aninhados
- [isolamento-de-assets-s3/](./isolamento-de-assets-s3/requirements.md) — Separação de buckets S3 e modo `ASSETS_LOCAL` em homologação

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `config/environments/production.rb` | Configuração S3, AssetSync, Redis, Sidekiq | 🟢 |
| `lib/weby/assets.rb` | `Weby::Assets` | 🟢 |
| `.gitlab-ci.yml` | Pipeline CI/CD Kaniko | 🟢 |
| `docker/{Dockerfile,Dockerfile-gitlab,docker-compose.yml,entrypoint.sh}` | Containers e entrypoint TLS | 🟢 |
| `config/initializers/{redis,sidekiq,paperclip,weby,assets}.rb` | Initializers críticos | 🟢 |
