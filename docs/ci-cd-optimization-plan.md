# Plano de Otimização do Pipeline CI/CD (`.gitlab-ci.yml`)

> Branch: `perf/ci-cd-pipeline` (criada a partir de `develop`)  
> Objetivo: reduzir o tempo médio de build/precompile/deploy de **~20 min** para **~2–4 min** em commits comuns (sem mudança de gems ou assets).  
> Relatório didático completo em PDF: [relatorio_otimizacao_cicd_weby.pdf](relatorio_otimizacao_cicd_weby.pdf).

---

## Gargalos identificados

| # | Gargalo | Arquivo(s) | Impacto estimado | Status |
| :---: | :--- | :--- | :--- | :---: |
| 1 | `COPY . /opt/weby` antes do `bundle install` (quebra cache do Kaniko em todo commit) | `docker/Dockerfile` | ~8–12 min / pipeline | [x] Concluído |
| 2 | `.dockerignore` não exclui `docs/`, `spec/`, `_reversa_*`, `*.md`, `*.pdf`, etc. | `.dockerignore` | Invalida cache + upload/snapshot maior | [x] Concluído |
| 3 | `precompile` sem cache do Sprockets (`tmp/cache/assets`), usando `--trace` e `assets:clean` antes de `assets:clobber` | `.gitlab-ci.yml` | ~3–6 min / pipeline | [x] Concluído |
| 4 | Tag `:latest` / `:${CI_COMMIT_SHORT_SHA}` sobrescrita entre `base` e `attach-assets` (+ runners distintos `kaniko` vs `docker`) | `.gitlab-ci.yml` | ~2–4 min + risco de corrida | [x] Concluído |
| 5 | Pipeline inteiro dispara mesmo em commits apenas de documentação (`README*.md`, `docs/**`) e sem `rules: changes:` para pular `precompile` | `.gitlab-ci.yml` | Evita pipelines de ~20 min desnecessários | [x] Concluído |
| 6 | Revisão do legado `docker/Dockerfile-precompile` (e limpeza de `Dockerfile.dev` / `docker-compose.dev.yml` da raiz) | `docker/Dockerfile-precompile`, `Dockerfile.dev`, `docker-compose.dev.yml` | Manutenção | [x] Concluído |
| 7 | Extração das imagens base OS (`os-builder` e `os-runtime`) para eliminar `apt-get` quando `Gemfile` mudar | `docker/Dockerfile.os-builder`, `docker/Dockerfile.os-runtime`, `docker/build-os-base.sh`, `docker/Dockerfile`, `.gitlab-ci.yml` | Elimina download de pacotes Debian | [x] Concluído |

---

## Ordem de implementação (uma por vez)

### Etapa 1 — `.dockerignore`
- Excluir arquivos que não fazem parte do runtime: `docs/`, `spec/`, `_reversa_sdd/`, `_reversa_docs/`, `_reversa_bugs/`, `.reversa/`, `.agents/`, `*.md`, `*.pdf`.
- Reduz o contexto enviado ao Kaniko e evita invalidar o cache por alterações de documentação.

### Etapa 2 — `docker/Dockerfile` (cache de gems no Kaniko)
- No estágio `base`:
  - Instalar apenas dependências necessárias para compilar gems (remover `ghostscript`, `gsfonts`, `fonts-dejavu-core`, `ntpdate`, `nodejs` do estágio `base`).
  - Executar `gem install bundler -v '2.4.20'` antes de copiar código.
  - Copiar apenas `Gemfile` e `Gemfile.lock` (e `.gemspec` de engines locais, se houver `path:` no `Gemfile`) antes de `bundle install --jobs 4 --retry 3 --without development test`.
- No estágio final:
  - Avaliar `COPY --chown=10001:10001` para reduzir duplicação de camada com `chown -R`.

### Etapa 3 — `.gitlab-ci.yml` (Kaniko cache explícito + tag intermediária)
- Adicionar `--cache-repo="${CI_REGISTRY_IMAGE}/cache"` e `--cache-ttl=168h` nas builds Kaniko.
- Publicar tag intermediária dedicada no job `base` (ex.: `:${CI_COMMIT_SHORT_SHA}-base`).
- Fazer `precompile` e `attach-assets` partirem da tag `-base`, e publicar `:latest` e `:${CI_COMMIT_SHORT_SHA}` apenas ao final do `attach-assets`.
- Alinhar runner tags (`kaniko` vs `docker`) conforme disponibilidade dos runners.

### Etapa 4 — `.gitlab-ci.yml` (`precompile` mais rápido e com cache)
- Reativar cache do Sprockets apontando para diretório gravável pelo usuário não-root (`10001:10001`), persistido no `cache:` do GitLab CI.
- Remover `--trace` de `assets:precompile`.
- Quando `ASSETS_LOCAL != "true"`, remover o `assets:clean` redundante antes do `assets:clobber` (salvar `.sprockets-manifest-*.json` e limpar `public/assets/*`).

### Etapa 5 — `.gitlab-ci.yml` (`rules: changes:`)
- Substituir `only:` por `rules:` para:
  - Não disparar rebuild completo em commits que alterem apenas documentação (`README*.md`, `docs/**`).
  - Pular ou otimizar `precompile` quando nenhum arquivo de asset for alterado.

### Etapa 6 — Validação
- Validar sintaxe do Compose: `docker compose --project-directory . -f docker/docker-compose.yml config`.
- Conferir YAML do `.gitlab-ci.yml` (sintaxe e âncoras).
- Revisar impacto na primeira execução após o merge (build fria) vs execuções seguintes (cache quente).

### Etapa 7 — Imagens Base OS (`os-builder` e `os-runtime`)
- Criados `docker/Dockerfile.os-builder` (pacotes de compilação Debian + `bundler 2.4.20`) e `docker/Dockerfile.os-runtime` (libs de runtime, `TZ`, `MALLOC_ARENA_MAX=2` e usuário `weby` `10001:10001`), além do script helper `docker/build-os-base.sh` (`--push`, `--export`, `--no-cache`, `TAG`).
- Atualizados `docker/Dockerfile` e `.gitlab-ci.yml` para usar `OS_BUILDER_IMAGE` e `OS_RUNTIME_IMAGE` (`ruby3.3.14-bookworm-v1`).
- Guia operacional e instruções de rollback (`backup/pre-os-base`): [os-base-images.md](os-base-images.md).

## Resultados medidos no GitLab CI

| Execução | Cenário | Tempo total | Variação vs baseline |
| :--- | :--- | :---: | :---: |
| **1ª pipeline** | Cache frio (populando `--cache-repo` e `tmp/cache/assets`) | `21m34s` | baseline |
| **2ª pipeline** | Cache quente (sem imagens base OS) | `9m04s` | **-12m30s (-57,9%)** |
| **3ª pipeline** | Com imagens base OS (validada no GitLab, gerando a base novamente) | `11m52s` | **-9m42s (-44,9%)** |
