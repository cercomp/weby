# Infraestrutura, Assets e Pipeline CI/CD, Contratos Operacionais (`contracts.md`)

> Contratos de variáveis de ambiente e estágios CI/CD (`doc_level: completo`). 🟢

## 1. Matriz de Modos de Assets / Storage

| Cenário | `STORAGE_BUCKET` | `STORAGE_BUCKET_ASSETS` | `ASSETS_LOCAL` | Comportamento no CI (`precompile`) | Comportamento em Runtime (`asset_host_for`) |
|---------|------------------|-------------------------|----------------|------------------------------------|---------------------------------------------|
| **Produção padrão (bucket único)** | `weby` | _(vazio)_ | `false` | `AssetSync` sobe para `weby`; clobber mantém só manifesto | `/up/*` e `/assets/*` apontam para `weby` |
| **Bucket separado para assets** | `weby` | `weby-homolog-assets` | `false` | `AssetSync` sobe para `weby-homolog-assets`; clobber mantém só manifesto | `/up/*` → `weby`, `/assets/*` → `weby-homolog-assets` |
| **Homologação com S3 de prod sem risco** | `weby` | _(qualquer)_ | `true` | `AssetSync` desabilitado; `public/assets/` preservado na imagem | `/up/*` → `weby`, `/assets/*` → servido local pelo Puma (`nil`) |

## 2. Contrato do Pipeline GitLab CI (`.gitlab-ci.yml`)

| Job | Stage | Dependência (`needs`) | Quando reexecutar após mudança de ENV |
|-----|-------|-----------------------|---------------------------------------|
| `base` | `build` | — | Mudança de código/Gemfile/Dockerfile |
| `precompile` | `precompile` | `base` | Mudança de `ASSETS_LOCAL`, `STORAGE_*_ASSETS`, JS/CSS |
| `attach-assets` | `precompile` | `precompile` (artifacts) | Sempre após `precompile` |
| `deploy` | `deploy` | Template `sysadmin/ci-cd` | Sempre após `attach-assets` ou mudança de ENV runtime (`STORAGE_BUCKET`, `REDIS_URL`) |
