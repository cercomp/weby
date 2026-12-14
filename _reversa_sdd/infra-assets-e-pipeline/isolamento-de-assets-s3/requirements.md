# Isolamento de Assets S3 (`infra-assets-e-pipeline/isolamento-de-assets-s3`)

> Caso de uso aninhado em `infra-assets-e-pipeline/`.

## Visão Geral
Permite testar uploads e álbuns reais do bucket S3 de produção em homologação sem que a pré-compilação de JS/CSS de homologação sobrescreva os assets estáticos da produção, oferecendo dois mecanismos complementares: `ASSETS_LOCAL=true` e `STORAGE_*_ASSETS`. 🟢

## Responsabilidades
- Desabilitar `AssetSync` e preservar `public/assets/` na imagem quando `ASSETS_LOCAL=true`. 🟢
- Direcionar `AssetSync` e `Weby::Assets.asset_host_for` para `STORAGE_*_ASSETS` (quando configurado e `ASSETS_LOCAL != true`). 🟢
- Manter `/up/<site>/albums/<id>` em `STORAGE_*_ALBUM` e `/up/*` em `STORAGE_*` independentemente do modo de assets. 🟢

## Regras de Negócio
- Precedência em `asset_host_for`: `/up/<site>/albums/<id>` → `/up/` → `ASSETS_LOCAL=true` (`nil`) → `STORAGE_*_ASSETS` → `STORAGE_*` (`lib/weby/assets.rb:12-21`). 🟢
- `config.public_file_server.enabled` ativa automaticamente quando `ASSETS_LOCAL == 'true'` (`production.rb:28`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Isolar assets compilados de uploads S3 via `ASSETS_LOCAL=true` ou `STORAGE_*_ASSETS` | Must | Nenhuma escrita ocorre no bucket de produção ao pré-compilar homologação |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança Operacional | Impedir regressão em produção durante testes de homologação | `.gitlab-ci.yml:71-78`, `config/environments/production.rb:91-113` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado STORAGE_BUCKET=weby, STORAGE_HOST=files.cercomp.ufg.br e ASSETS_LOCAL=true
Quando asset_host_for recebe "/up/1/o/logo.png" e "/assets/base.js"
Então retorna "//files.cercomp.ufg.br/weby" para "/up/1/o/logo.png" e nil para "/assets/base.js"
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Isolamento `ASSETS_LOCAL` e `STORAGE_*_ASSETS` | Must | Garante homologação segura com mídia real de produção |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `lib/weby/assets.rb` | `Weby::Assets.asset_host_for`, `s3_host_for` | 🟢 |
| `config/environments/production.rb` | `AssetSync.configure`, `public_file_server` | 🟢 |
| `.gitlab-ci.yml` | Job `precompile` | 🟢 |
