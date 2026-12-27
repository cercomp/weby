# Guia de Rollout e Evolução — Sistema de Uploads do Weby

> Consolidado após conclusão e merge em `develop` das **Fases 0, 1, 2 e 3** (branch `develop`, commits `f8bc00626` → `9de53b245`).

---

## 1. Pré-requisitos de Infraestrutura e CI/CD

- **Imagens base OS v2:** `os-builder:ruby3.3.14-bookworm-v2` e `os-runtime:ruby3.3.14-bookworm-v2` (inclui `libvips42` e `libvips-tools` para processamento assíncrono e WebP).
- **Gem instalada no build:** `shrine 3.12.1` (instalada automaticamente pelo `bundle install` no pipeline Kaniko).
- **Webhook de deploy (`sysadmin/ci-cd`):** confirmar que o handler `/hooks/deploy` na VM lê o campo `post_deploy_command` do JSON enviado pelo `.gitlab-ci.yml` (`POST_DEPLOY_COMMAND: "bundle exec rails db:migrate"`).

---

## 2. Passo a Passo de Rollout (Homologação e Produção)

### Passo 1 — Verificar Migrations
Se o handler `/hooks/deploy` já executar `post_deploy_command`, apenas confirme o status:
```bash
docker compose -f docker-compose.yml exec weby bundle exec rails db:migrate:status
```
Caso ainda seja manual:
```bash
docker compose -f docker-compose.yml exec weby bundle exec rails db:migrate
```
Migration esperada como `up`:
- `20261226214000 AddShrineDataToUploads` (aditiva: adiciona `repositories.archive_data`, `album_photos.image_data` em JSONB e índice parcial em `repositories.deleted_at`).

### Passo 2 — Executar o Backfill Shrine (obrigatório para popular metadados antigos)
O `BackfillShrineDataJob` é **100% idempotente** e **não faz re-upload** no S3/Ceph (reaproveita diretamente os caminhos `/up/:site_id/...`):

```bash
# Via Sidekiq (recomendado em produção):
docker compose -f docker-compose.yml exec weby \
  bundle exec rails runner "BackfillShrineDataJob.perform_later"

# Ou síncrono (útil em homologação/bases menores):
docker compose -f docker-compose.yml exec weby \
  bundle exec rails runner "puts BackfillShrineDataJob.perform_now.inspect"
```

### Passo 3 — Validar Backfill e `libvips`
```bash
docker compose -f docker-compose.yml exec weby bundle exec rails runner "
  puts({
    repos_sem_shrine: Repository.unscoped.where(\"archive_data = '{}'::jsonb OR archive_data IS NULL\").count,
    fotos_sem_shrine: AlbumPhoto.where(\"image_data = '{}'::jsonb OR image_data IS NULL\").count,
    vips_disponivel: Weby::MediaVariantProcessor.vips_available?
  }.inspect)
"
```
Resultado esperado: `repos_sem_shrine: 0`, `fotos_sem_shrine: 0`, `vips_disponivel: true`.

### Passo 4 — Configurar CORS mínimo no Bucket S3/Ceph
Gere a política recomendada para os domínios institucionais:
```bash
docker compose -f docker-compose.yml exec weby \
  bundle exec rails runner "puts JSON.pretty_generate(Weby::DirectUploadService.cors_policy(allowed_origins: ['https://*.ufg.br']))"
```
Aplique a regra retornada no bucket de uploads (e no bucket de álbuns, se dedicado).

### Passo 5 — Governança de Lixeira e Uso por Site
```bash
# Simulação (dry-run) de limpeza de arquivos na lixeira há mais de 30 dias:
docker compose -f docker-compose.yml exec weby \
  bundle exec rails runner "puts PurgeTrashedRepositoriesJob.perform_now(30, dry_run: true).inspect"

# Consultar consumo de armazenamento de um site:
docker compose -f docker-compose.yml exec weby \
  bundle exec rails runner "puts Weby::MediaGovernanceService.storage_usage_for_site(2).inspect"
```

### Rollback Seguro
Como o código opera em modo **dual-read** (Shrine → fallback transparente para Paperclip) e as colunas legadas não foram removidas, um rollback de imagem não perde arquivos nem quebra URLs existentes.

---

## 3. Melhorias Entregues e Benefícios Práticos

| Dimensão | Antes | Agora (Fases 0–3) |
| --- | --- | --- |
| **Limites de upload** | `Repository` sem validação; `AlbumPhoto` até 100 GB | Teto real de `20 MB` centralizado via `Weby::StorageClient` (override de 1 MB em álbuns mantido) |
| **Segurança de arquivos** | `do_not_validate_attachment_file_type` | Allowlist MIME + bloqueio de extensões perigosas + *magic bytes* (`marcel 1.2.1`) |
| **Reprocessamento** | Síncrono em `GET show` e `PATCH update` | Removido do `show`; restrito a `will_crop?` no `update` |
| **Processamento de imagem** | ImageMagick síncrono no Puma | `libvips42`/`vipsthumbnail` + fila `media_processing` + WebP com *strip* EXIF |
| **Backups de site** | `file.get.body.read` + `send_data` em RAM | `Weby::SiteBackupService` + Sidekiq + S3 *Presigned URL* (`302`) |
| **Configuração S3/Ceph** | Duplicada em 5 arquivos | 100% unificada em `Weby::StorageClient` |
| **Frontend de upload** | Até 100 AJAX paralelos + `FileReader.readAsDataURL` | Fila FIFO 4×, `URL.createObjectURL` + `revokeObjectURL`, dropzone acessível (`aria-live`) |
| **Direct Upload S3** | 100% dos bytes passavam pelo Puma | `POST /admin/uploads/presign` e `/complete` (`PUT` direto com fallback local automático) |
| **Persistência / Futuro** | Fork `paperclip 6.1.0` (EOL) | `shrine 3.12.1` com *dual-read*, chaves determinísticas `/up/:site_id/...` e governança |
| **Testes automatizados** | Sem cobertura específica | **47 specs isolados (`--network none`), 0 falhas** |

---

## 4. Possíveis Avanços Futuros

1. **Remoção definitiva do legado (PR de limpeza):** após confirmar 100% do *backfill* em produção, remover `paperclip`, `config/initializers/paperclip.rb` e `vendor/assets/javascripts/fileupload/`.
2. **Upload direto completo + Multipart:** plugar `WebyUploader` diretamente nos envios de `repositories.new.js`, `albums.photos.js` e modal do TinyMCE, adicionando *Multipart Upload* para arquivos acima de `5 MB`.
3. **Imagens responsivas (`<picture>` / WebP / `srcset`):** servir automaticamente os derivativos `.webp` gerados pelo `libvips` nos temas públicos para reduzir ainda mais o peso das páginas.
4. **Painel de governança e cotas por site:** expor `Weby::MediaGovernanceService.storage_usage_for_site` no admin global com alertas de cota e rotina agendada de limpeza de órfãos no S3/Ceph.
5. **Antivírus assíncrono (ClamAV):** inspecionar arquivos enviados para `tmp/uploads/` em fila Sidekiq antes de promover para o prefixo público `/up/`.
6. **Segurança no webhook de deploy:** migrar `DEPLOY_TARGET_SCHEME` para `https` (ou mTLS) e validar allowlist estrita de `post_deploy_command` na VM.
