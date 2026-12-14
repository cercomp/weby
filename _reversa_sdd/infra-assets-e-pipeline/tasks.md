# Infraestrutura, Assets e Pipeline CI/CD, Tarefas de Implementação

## Pré-requisitos
- [ ] Runners GitLab com suporte a Kaniko (`tags: kaniko`, `docker`)
- [ ] Variáveis de ambiente por branch (`develop` / `master`) configuradas no GitLab CI

## Tarefas
- [ ] T-01, Documentar matriz oficial de variáveis ENV por ambiente (`develop`/homologação vs `master`/produção) garantindo `ASSETS_LOCAL=true` ou `STORAGE_BUCKET_ASSETS` distinto em homologação
  - Origem no legado: `config/environments/production.rb:28,91-113`, `.gitlab-ci.yml:66-78`, `docker/.env.example`
  - Critério de pronto: Checklist operacional impede homologação de sobrescrever bucket de produção
  - Confiança: 🟢

- [ ] T-02, Planejar atualização gradual de `config.load_defaults 5.0` → `8.1` e eliminação dos shims de compatibilidade + dupla dependência jQuery
  - Origem no legado: `config/application.rb:12`, `Gemfile:21,85`, `config/initializers/*compat*.rb`
  - Critério de pronto: Roadmap incremental aprovado com suíte RSpec + Playwright E2E verde em cada etapa
  - Confiança: 🟡

## Tarefas de Teste
- [ ] TT-01, Testar `Weby::Assets.asset_host_for` em todos os cenários (`ASSETS_LOCAL=true/false`, `STORAGE_*_ASSETS`, AWS vs Ceph path-style, fallback `AssetHost`)
- [ ] TT-02, Validar pipeline `precompile` + `attach-assets` verificando presença de `public/assets/` quando `ASSETS_LOCAL=true`

## Ordem Sugerida
1. TT-01 → T-01 → TT-02 → T-02

## Lacunas Pendentes (🔴)
Nenhuma lacuna aberta.
