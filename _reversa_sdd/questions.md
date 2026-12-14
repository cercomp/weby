# Perguntas para Validação — Weby

> Gerado pelo **Revisor** (Reversa v1.3.6, `answer_mode = file`) em `2026-12-05`
> Preencha o campo `**Resposta:**` de cada pergunta e avise quando terminar (digite `/reversa` para reclassificar as specs).

---

## Pergunta 1

**Contexto:** Módulo `extensions_engines` — `vendor/engines/acadufg/init.rb:1` (registro comentado) e tabela `acadufg_settings` em `db/schema.rb:17-23`.
**Spec afetada:** [`_reversa_sdd/extensoes-e-engines/requirements.md`](./extensoes-e-engines/requirements.md) e [`_reversa_sdd/extensoes-e-engines/tasks.md`](./extensoes-e-engines/tasks.md)
**Pergunta:** A engine `acadufg` foi oficialmente descontinuada ou é ativada em algum ambiente via `Gemfile-ext`/override externo? Deve permanecer no escopo de manutenção?
**Impacto:** Define se a spec deve classificá-la definitivamente como depreciada/removível ou documentar seu comportamento em produção.

**Resposta:** <!-- não tenho certeza precisa verificar -->

---

## Pergunta 2

**Contexto:** Módulo `multisite_core` — `app/controllers/application_controller.rb:205` (`#TODO This is only counting the global counter on each model, Stats are off for now`) e tabela `views` em `db/schema.rb:637-656`.
**Spec afetada:** [`_reversa_sdd/nucleo-multissite/requirements.md`](./nucleo-multissite/requirements.md) e [`_reversa_sdd/nucleo-multissite/design.md`](./nucleo-multissite/design.md)
**Pergunta:** As estatísticas granulares baseadas na tabela `views` (`/admin/stats`) ainda são necessárias para relatórios históricos ou serão definitivamente descontinuadas em favor do Google Analytics e dos contadores `view_count`?
**Impacto:** Define se a persistência detalhada em `views` precisa ser reativada ou arquivada/removida do schema futuro.

**Resposta:** <!-- por enquanto deixe como está -->

---

## Pergunta 3

**Contexto:** Módulo `api_v1` — `app/controllers/api/v1/base_controller.rb:18-29` (`authenticate_app` ignora coluna `apps.active` e `authenticate_api_user` está comentado).
**Spec afetada:** [`_reversa_sdd/api-rest-v1/requirements.md`](./api-rest-v1/requirements.md) e [`_reversa_sdd/api-rest-v1/tasks.md`](./api-rest-v1/tasks.md)
**Pergunta:** Quais sistemas externos do Cercomp/UFG consomem `/api/v1/*` hoje? Podemos passar a exigir `apps.active == true` e restringir tokens via query string sem quebrar integrações em produção?
**Impacto:** Define as regras de revogação de credenciais e hardening da API REST v1.

**Resposta:** <!-- Deixe como está por enquanto -->

---

## Pergunta 4

**Contexto:** Módulo `albums_gallery` — `lib/weby/album_zip_service.rb:38-40,223-233` grava caches versionados em `up/<site_id>/albums/<album_id>/cache/album_<version>.zip` sem apagar versões anteriores ao editar o álbum.
**Spec afetada:** [`_reversa_sdd/galeria-de-albuns/download-zip-assincrono/design.md`](./galeria-de-albuns/download-zip-assincrono/design.md) e [`tasks.md`](./galeria-de-albuns/download-zip-assincrono/tasks.md)
**Pergunta:** Existe regra de lifecycle configurada no Ceph/S3 para expirar automaticamente objetos `*/cache/album_*.zip`, ou o worker Sidekiq deve limpar versões antigas do álbum?
**Impacto:** Define se o cleanup de cache ZIP é responsabilidade da infraestrutura S3 ou requisito funcional do `AlbumZipService`.

**Resposta:** `tem que ser tratado pelo sistema, a infra não trata isso` — **Resolvida em `2026-12-05`**: implementada limpeza automática de caches ZIP obsoletos/órfãos (S3/Ceph e disco local) em `Weby::AlbumZipService.purge_caches_for` / `cleanup_stale_caches!`, `CleanupAlbumZipCacheJob` (fila `zip_downloads`), callbacks `after_commit` em `Album` e `AlbumPhoto`, e rake task `weby:albums:cleanup_stale_zips` (`DRY_RUN=1` padrão).

---

## Pergunta 5

**Contexto:** Módulos `auth_rbac`, `multisite_core` e `cms_pages_menus` — fallback Authlogic SHA512×20 em `app/models/user.rb:161-170` e uso de `eval()` sobre strings do banco em `Role#permissions_hash`, `Skin#variables` e `Component#settings_map`.
**Spec afetada:** [`_reversa_sdd/autenticacao-e-rbac/tasks.md`](./autenticacao-e-rbac/tasks.md), [`_reversa_sdd/nucleo-multissite/tasks.md`](./nucleo-multissite/tasks.md), [`_reversa_sdd/cms-paginas-e-menus/tasks.md`](./cms-paginas-e-menus/tasks.md)
**Pergunta:** (a) Ainda existem usuários ativos que dependem do fallback Authlogic? (b) Existe algum script ou sistema externo que leia diretamente as colunas `roles.permissions`, `skins.variables` ou `components.settings` no formato Ruby Hash, impedindo sua migração para JSON seguro?
**Impacto:** Libera a eliminação segura do risco crítico de RCE (`eval`) (DT-01) e do código legado Authlogic.

**Resposta:** <!-- não existe script externo que lê isso, pode ser ajustado -->
