#!/usr/bin/env bash
set -euo pipefail

# Gera as imagens base OS do Weby (os-builder e os-runtime) a partir de
# docker/Dockerfile.os-builder e docker/Dockerfile.os-runtime.
#
# Uso:
#   ./docker/build-os-base.sh                # build local
#   ./docker/build-os-base.sh --push         # build + push para o registry
#   ./docker/build-os-base.sh --export       # build + gera .tar.gz offline
#   ./docker/build-os-base.sh --no-cache     # build sem cache Docker
#   TAG=ruby3.3.14-bookworm-v2 ./docker/build-os-base.sh --push

REGISTRY="${REGISTRY:-registry.cercomp.ufg.br/sysadmin/weby}"
TAG="${TAG:-ruby3.3.14-bookworm-v1}"

PUSH=false
EXPORT=false
NO_CACHE=()

for arg in "$@"; do
  case "$arg" in
    --push)
      PUSH=true
      ;;
    --export)
      EXPORT=true
      ;;
    --no-cache)
      NO_CACHE=(--no-cache)
      ;;
    -h|--help)
      sed -n '4,12p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "Erro: opção desconhecida '$arg'. Use --help." >&2
      exit 1
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

BUILDER_LOCAL="weby-os-builder:${TAG}"
RUNTIME_LOCAL="weby-os-runtime:${TAG}"
BUILDER_REMOTE="${REGISTRY}/os-builder:${TAG}"
RUNTIME_REMOTE="${REGISTRY}/os-runtime:${TAG}"

echo "==> Construindo ${BUILDER_LOCAL} (${BUILDER_REMOTE})..."
docker build "${NO_CACHE[@]}" \
  -f "${ROOT_DIR}/docker/Dockerfile.os-builder" \
  -t "${BUILDER_LOCAL}" \
  -t "${BUILDER_REMOTE}" \
  "${ROOT_DIR}/docker"

echo "==> Construindo ${RUNTIME_LOCAL} (${RUNTIME_REMOTE})..."
docker build "${NO_CACHE[@]}" \
  -f "${ROOT_DIR}/docker/Dockerfile.os-runtime" \
  -t "${RUNTIME_LOCAL}" \
  -t "${RUNTIME_REMOTE}" \
  "${ROOT_DIR}/docker"

if [ "${EXPORT}" = "true" ]; then
  ARCHIVE="${ROOT_DIR}/weby-os-base-${TAG}.tar.gz"
  echo "==> Exportando backup offline para ${ARCHIVE}..."
  docker save "${BUILDER_LOCAL}" "${RUNTIME_LOCAL}" | gzip > "${ARCHIVE}"
  echo "==> Arquivo gerado: ${ARCHIVE}"
fi

if [ "${PUSH}" = "true" ]; then
  echo "==> Enviando imagens para ${REGISTRY}..."
  docker push "${BUILDER_REMOTE}"
  docker push "${RUNTIME_REMOTE}"
fi

echo "==> Concluído com sucesso."
docker images --format 'table {{.Repository}}\t{{.Tag}}\t{{.ID}}\t{{.Size}}' \
  | awk 'NR==1 || /weby-os-|\/os-(builder|runtime)/'
