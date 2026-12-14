# Fluxograma — Módulo `infra_assets_pipeline`

> Gerado pelo **Arqueólogo** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

## Pipeline CI/CD (Kaniko) e Resolução de Storage/Assets em Produção e Homologação

```mermaid
flowchart TD
    Push["Git push em develop ou master"] --> Base["Stage build: Kaniko constrói imagem base (docker/Dockerfile, Ruby 3.3.14 + Bootsnap)"]
    Base --> Prec["Stage precompile: bundle exec rake assets:precompile"]
    Prec --> LocalFlag{"ASSETS_LOCAL == true?"}
    LocalFlag -->|Sim| KeepLocal["AssetSync desabilitado; mantém public/assets/ no artifact"]
    LocalFlag -->|Não| SyncS3["AssetSync envia assets para STORAGE_BUCKET_ASSETS (ou STORAGE_BUCKET); faz clobber mantendo só .sprockets-manifest"]
    KeepLocal --> Attach["Stage precompile (attach-assets): Kaniko empacota public/assets/ via Dockerfile-gitlab"]
    SyncS3 --> Attach
    Attach --> Deploy["Stage deploy: webhook sysadmin/ci-cd"]

    Runtime["Requisição em runtime: Weby::Assets.asset_host_for(source)"] --> PathType{"Prefixo do source"}
    PathType -->|/up/<site>/albums/<id>| BucketAlb["STORAGE_HOST_ALBUM / STORAGE_BUCKET_ALBUM (fallback STORAGE_*)"]
    PathType -->|/up/*| BucketUp["STORAGE_HOST / STORAGE_BUCKET"]
    PathType -->|/assets/*| IsLocal{"ASSETS_LOCAL == true?"}
    IsLocal -->|Sim| ServePuma["retorna nil -> Puma serve local de public/assets"]
    IsLocal -->|Não| BucketAst["STORAGE_HOST_ASSETS / STORAGE_BUCKET_ASSETS (fallback STORAGE_*)"]
```
