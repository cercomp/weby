# ADR-004: Isolamento de Assets Estáticos em Homologação via `ASSETS_LOCAL` e `STORAGE_*_ASSETS`

- **Status:** Aceito (Retroativo) — 🟢 CONFIRMADO
- **Data estimada:** 2026-12-02 a 2026-12-04 (`20657ed7c`, `34bca3f74`, `e6d1b56bb`)
- **Contexto:** Para homologar fielmente arquivos, uploads e álbuns existentes em produção, o ambiente de homologação precisa ler o bucket S3 de produção (`STORAGE_BUCKET` / `STORAGE_BUCKET_ALBUM`). Porém, o `AssetSync` no estágio `precompile` enviava os assets compilados de homologação para o mesmo bucket `STORAGE_BUCKET`, sobrescrevendo JS/CSS de produção.
- **Decisão:** Separar a configuração de assets estáticos da configuração de uploads:
  1. Suportar variáveis dedicadas `STORAGE_BUCKET_ASSETS`, `STORAGE_HOST_ASSETS`, `STORAGE_ACCESS_KEY_ASSETS`, `STORAGE_ACCESS_SECRET_ASSETS` e `STORAGE_REGION_ASSETS` (com fallback para `STORAGE_*`).
  2. Suportar `ASSETS_LOCAL=true`, que desabilita `AssetSync`, preserva `public/assets/` na imagem gerada pelo CI (`.gitlab-ci.yml:74-78`), habilita `public_file_server` no Puma e faz `Weby::Assets.asset_host_for` retornar `nil` para `/assets/*` enquanto mantém URLs S3 para `/up/*`.
- **Impacto:** Elimina o risco de homologação corromper assets de produção mantendo 100% de compatibilidade com a validação real de mídias e álbuns do S3.
