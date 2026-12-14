# ADR-002: Pipeline CI/CD Zero-Trust com Kaniko e Deploy via Webhook

- **Status:** Aceito (Retroativo) — 🟢 CONFIRMADO
- **Data estimada:** 2026-11-13 a 2026-12-01 (`e04656d99`, `038d9c627`, `cf886f079`, `97a4c1901`)
- **Contexto:** Builds Docker tradicionais com Docker-in-Docker (`dind`) exigem privilégios elevados no runner GitLab, aumentando a superfície de risco da infraestrutura do Cercomp. Além disso, o deploy precisava ser padronizado entre branches `develop` e `master`.
- **Decisão:** Migrar os estágios de build de imagem (`base` e `attach-assets`) para **Kaniko** (`gcr.io/kaniko-project/executor:v1.23.2-debug`) sem root/socket no host, encadear estágios via DAG (`needs`) com pré-compilação de assets em job isolado (`precompile`) e delegar o estágio `deploy` ao template centralizado `sysadmin/ci-cd` (`/templates/deploy-webhook.yml`).
- **Impacto:** Elimina dependência de `dind` privilegiado, reduz tempo de boot com Bootsnap pré-compilado na imagem (`docker/Dockerfile:57`) e desacopla o deploy via webhook pull-based.
