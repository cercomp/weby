# Imagens Base OS do Weby (`os-builder` e `os-runtime`)

Guia operacional para gerar, armazenar, atualizar e reverter as imagens base OS utilizadas no build Docker e no pipeline GitLab CI do Weby.

## 1. Objetivo

Separar os pacotes Debian do `docker/Dockerfile` em duas imagens base versionadas elimina o download e a instalação de pacotes `apt` quando `Gemfile`, `Gemfile.lock` ou código da aplicação mudam:

| Imagem | Dockerfile | Papel | Conteúdo principal |
| :--- | :--- | :--- | :--- |
| `os-builder` | [Dockerfile.os-builder](../docker/Dockerfile.os-builder) | Estágio `base` (compila e instala gems) | `ruby:3.3.14-slim-bookworm`, `build-essential`, `git`, `curl`, bibliotecas `-dev` e `bundler 2.4.20` |
| `os-runtime` | [Dockerfile.os-runtime](../docker/Dockerfile.os-runtime) | Estágio final (runtime) | `ruby:3.3.14-slim-bookworm`, `imagemagick`, `ghostscript`, `nodejs`, `tzdata`, `ntpdate`, `file`, fontes, `TZ=America/Sao_Paulo`, `MALLOC_ARENA_MAX=2` e usuário `weby` (`10001:10001`) |

## 2. Como gerar as imagens

### Opção A — Script automatizado (`docker/build-os-base.sh`)

```bash
# Build local (gera tags locais e tags do registry)
./docker/build-os-base.sh

# Build + push para o registry
./docker/build-os-base.sh --push

# Gerar nova versão (ex.: v2)
TAG=ruby3.3.14-bookworm-v2 ./docker/build-os-base.sh --push

# Exportar backup offline em .tar.gz
./docker/build-os-base.sh --export
```

### Opção B — Comandos manuais

```bash
REGISTRY="registry.cercomp.ufg.br/sysadmin/weby"
TAG="ruby3.3.14-bookworm-v1"

# Build da imagem builder
docker build \
  -f docker/Dockerfile.os-builder \
  -t "weby-os-builder:${TAG}" \
  -t "${REGISTRY}/os-builder:${TAG}" \
  docker

# Build da imagem runtime
docker build \
  -f docker/Dockerfile.os-runtime \
  -t "weby-os-runtime:${TAG}" \
  -t "${REGISTRY}/os-runtime:${TAG}" \
  docker
```

### Publicação no Registry do GitLab

```bash
docker login registry.cercomp.ufg.br
docker push "${REGISTRY}/os-builder:${TAG}"
docker push "${REGISTRY}/os-runtime:${TAG}"
```

### Backup offline (opcional)

```bash
docker save "weby-os-builder:${TAG}" "weby-os-runtime:${TAG}" \
  | gzip > "weby-os-base-${TAG}.tar.gz"

# Para restaurar em outra máquina:
# gunzip -c "weby-os-base-${TAG}.tar.gz" | docker load
```

## 3. Como atualizar a versão no projeto

Quando um pacote Debian ou a versão do Ruby mudar:

1. Edite [docker/Dockerfile.os-builder](../docker/Dockerfile.os-builder) e/ou [docker/Dockerfile.os-runtime](../docker/Dockerfile.os-runtime).
2. Gere e publique com uma **nova tag** (nunca sobrescreva a tag anterior se quiser rollback imediato):
   ```bash
   TAG=ruby3.3.14-bookworm-v2 ./docker/build-os-base.sh --push
   ```
3. Atualize a tag em:
   - [docker/Dockerfile](../docker/Dockerfile) (`OS_BUILDER_IMAGE` e `OS_RUNTIME_IMAGE`)
   - [.gitlab-ci.yml](../.gitlab-ci.yml) (`OS_BUILDER_IMAGE` e `OS_RUNTIME_IMAGE` em `variables:`)
4. Valide o Compose:
   ```bash
   docker compose --project-directory . -f docker/docker-compose.yml config --quiet
   ```

## 4. Como voltar ao comportamento anterior (rollback)

Existem três formas de reverter, do mais rápido ao completo:

### Opção 1 — Reverter apenas os arquivos para a tag `backup/pre-os-base`

A tag git `backup/pre-os-base` foi criada no commit `2bc8576c2` (`develop`), antes da alteração:

```bash
git checkout backup/pre-os-base -- docker/Dockerfile .gitlab-ci.yml
```

Se quiser também remover os arquivos criados para as imagens base:

```bash
rm -f docker/Dockerfile.os-builder docker/Dockerfile.os-runtime docker/build-os-base.sh
```

### Opção 2 — Voltar o branch inteiro para o estado anterior

```bash
git checkout backup/pre-os-base
```

### Opção 3 — Reverter um commit já feito

```bash
git revert <SHA_DO_COMMIT>
```

> **Dica:** enquanto a tag antiga (`ruby3.3.14-bookworm-v1`) permanecer no registry, também é possível fazer rollback de versão apenas alterando `OS_BUILDER_IMAGE` e `OS_RUNTIME_IMAGE` nas variáveis do GitLab CI, sem alterar arquivos do repositório.

## 5. Resultado da validação no GitLab CI

| Execução | Cenário | Tempo total | Variação vs baseline (`21m34s`) |
| :--- | :--- | :---: | :---: |
| **1ª pipeline** | Cache frio (sem imagens base OS) | `21m34s` | baseline |
| **2ª pipeline** | Cache quente (sem imagens base OS) | `9m04s` | **-12m30s (-57,9%)** |
| **3ª pipeline** | Com imagens base OS (`ruby3.3.14-bookworm-v1`), gerando a base novamente | `11m52s` | **-9m42s (-44,9%)** |

A 3ª execução validou no GitLab o funcionamento ponta a ponta com `os-builder` e `os-runtime` (`25f86e9ed`). Como a alteração no `docker/Dockerfile` exigiu gerar novamente a camada base da aplicação/gems, o tempo ficou em **`11m52s`** — ainda **9m42s mais rápido** que a build fria original (`21m34s`). Em execuções subsequentes com cache quente, tanto o `apt-get` quanto o `bundle install` permanecem reaproveitados.
