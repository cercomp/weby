# Diagrama C4 — Nível 2: Containers — Weby

> Gerado pelo **Arquiteto** (Reversa v1.3.6) | Confiança: 🟢 CONFIRMADO

```mermaid
flowchart TB
    Proxy["Proxy Reverso Institucional (NGINX / Apache HTTPS)"]

    subgraph DockerStack["Stack Weby (docker/docker-compose.yml)"]
        Web["Container weby (Puma 8 + Rails 8.1 + 5 Engines + Sprockets/public assets)"]
        Worker["Container worker (Sidekiq 7.3 — filas zip_downloads e default)"]
        Redis["Container redis (Redis 7 Alpine — Cache, Filas, Views Buffer, Locks)"]
    end

    PG["Banco de Dados PostgreSQL (37 tabelas multi-tenant)"]
    S3Uploads["S3 / Ceph — Bucket Uploads (STORAGE_BUCKET)"]
    S3Albums["S3 / Ceph — Bucket Álbuns e Cache ZIP (STORAGE_BUCKET_ALBUM)"]
    S3Assets["S3 / Ceph — Bucket Assets Estáticos (STORAGE_BUCKET_ASSETS, opcional se ASSETS_LOCAL=true)"]
    ES["Elasticsearch 7+ (Opcional via ELASTICSEARCH_URL)"]

    Proxy -->|"HTTP / HTTPS (porta 3000)"| Web
    Web -->|"SQL (pg)"| PG
    Web -->|"Cache, HINCRBY views, Enqueue Jobs, Lock ZIP"| Redis
    Worker -->|"Consume jobs, Lock/Status ZIP, Flush views"| Redis
    Worker -->|"Atualiza view_count em lote"| PG
    Web -->|"Upload/Leitura Paperclip + Backup"| S3Uploads
    Web -->|"Upload fotos + gera Presigned URLs ZIP"| S3Albums
    Worker -->|"Stream fotos originais + upload cache ZIP"| S3Albums
    Web -.->|"AssetSync / asset_host (se ASSETS_LOCAL != true)"| S3Assets
    Web -.->|"Searchkick index/search"| ES
```
