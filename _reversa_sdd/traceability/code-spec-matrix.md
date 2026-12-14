# Code / Spec Matrix — Weby

> Gerado pelo **Redator** (Reversa v1.3.6) em `2026-12-05`
> Rastreabilidade entre arquivos-chave do código legado e as units geradas em `_reversa_sdd/` (`granularity: hybrid`).

---

| Arquivo do legado | Unit correspondente | Cobertura |
|-------------------|---------------------|-----------|
| `app/models/site.rb` | `nucleo-multissite/` | 🟢 |
| `app/models/skin.rb` | `nucleo-multissite/` | 🟢 |
| `app/models/style.rb` | `nucleo-multissite/` | 🟢 |
| `app/models/activity_record.rb` | `nucleo-multissite/` | 🟢 |
| `app/models/grouping.rb`, `locale.rb`, `setting.rb`, `notification.rb`, `view.rb` | `nucleo-multissite/` | 🟡 |
| `app/controllers/application_controller.rb` | `nucleo-multissite/`, `autenticacao-e-rbac/` | 🟢 |
| `lib/weby/subdomain.rb`, `global_domain.rb`, `multisites.rb` | `nucleo-multissite/resolucao-de-tenant/` | 🟢 |
| `lib/weby/views_sync_service.rb`, `app/jobs/sync_views_job.rb` | `nucleo-multissite/`, `galeria-de-albuns/visualizacoes-e-lightbox/` | 🟢 |
| `app/controllers/sites/admin/backups_controller.rb` | `nucleo-multissite/backup-e-importacao/` | 🟢 |
| `app/controllers/admin/*_controller.rb` (10 controllers) | `nucleo-multissite/`, `autenticacao-e-rbac/` | 🟡 |
| `app/models/user.rb`, `role.rb`, `auth_source.rb`, `user_login_history.rb` | `autenticacao-e-rbac/` | 🟢 |
| `app/controllers/sessions_controller.rb`, `omniauth_callbacks_controller.rb` | `autenticacao-e-rbac/login-ldap-e-shibboleth/` | 🟢 |
| `app/controllers/{registrations,passwords,profiles,simple_captcha}_controller.rb` | `autenticacao-e-rbac/` | 🟡 |
| `lib/weby/rights.rb`, `lib/weby/config/{rights,roles}.yml` | `autenticacao-e-rbac/controle-de-permissoes/` | 🟢 |
| `app/models/page.rb`, `app/models/concerns/{trashable,has_slug,page_elastic}.rb` | `cms-paginas-e-menus/gestao-de-paginas-e-busca/` | 🟢 |
| `app/models/menu.rb`, `menu_item.rb`, `repository.rb`, `posts_repository.rb`, `component.rb` | `cms-paginas-e-menus/menus-componentes-e-repositorio/` | 🟢 |
| `lib/weby/content_i18n.rb`, `lib/weby/components/*`, `lib/weby/themes/*` | `cms-paginas-e-menus/` | 🟢 |
| `app/controllers/sites/{pages,searches,components}_controller.rb` | `cms-paginas-e-menus/` | 🟡 |
| `app/controllers/sites/admin/{pages,menus,repositories,components,skins,styles,layouts}_controller.rb` | `cms-paginas-e-menus/`, `nucleo-multissite/` | 🟡 |
| `app/models/album.rb`, `album_photo.rb`, `album_tag.rb`, `lib/weby/extensions/gallery.rb` | `galeria-de-albuns/` | 🟢 |
| `app/controllers/sites/albums_controller.rb`, `lib/weby/album_zip_service.rb`, `app/jobs/generate_album_zip_job.rb` | `galeria-de-albuns/download-zip-assincrono/` | 🟢 |
| `app/controllers/sites/album_photos_controller.rb` | `galeria-de-albuns/visualizacoes-e-lightbox/` | 🟢 |
| `app/controllers/sites/admin/{albums,album_photos,album_tags}_controller.rb` | `galeria-de-albuns/` | 🟡 |
| `app/controllers/api/api_controller.rb`, `app/controllers/api/v1/base_controller.rb`, `app/models/app.rb` | `api-rest-v1/` | 🟢 |
| `app/controllers/api/v1/sites_controller.rb` | `api-rest-v1/provisionamento-de-sites/` | 🟢 |
| `app/controllers/api/v1/{pages,menus,menu_items,components,users,locales,themes,groupings}_controller.rb` | `api-rest-v1/`, `openapi/weby-api-v1.yaml` | 🟢 |
| `app/serializers/*.rb`, `swagger/v1/swagger.yaml` | `api-rest-v1/`, `openapi/weby-api-v1.yaml` | 🟢 |
| `app/models/extension.rb`, `lib/weby/extension.rb` | `extensoes-e-engines/` | 🟢 |
| `vendor/engines/journal/**/*` | `extensoes-e-engines/noticias-e-newsletters/` | 🟢 |
| `vendor/engines/calendar/**/*`, `vendor/engines/sticker/**/*`, `vendor/engines/feedback/**/*` | `extensoes-e-engines/eventos-banners-e-feedback/` | 🟢 |
| `vendor/engines/acadufg/**/*` | `extensoes-e-engines/` (desativado — Q-01) | 🟡 |
| `config/environments/production.rb`, `lib/weby/assets.rb`, `.gitlab-ci.yml` | `infra-assets-e-pipeline/isolamento-de-assets-s3/` | 🟢 |
| `config/application.rb`, `config/routes.rb`, `config/initializers/*.rb`, `config/{puma,sidekiq,database}.yml` | `infra-assets-e-pipeline/` | 🟢 |
| `docker/{Dockerfile,Dockerfile-gitlab,docker-compose.yml,entrypoint.sh}` | `infra-assets-e-pipeline/` | 🟢 |
| `app/mailers/site_mailer.rb`, `app/helpers/*.rb`, `app/views/**/*.erb` | Transversal (views/helpers/mailer) | 🟡 |
| `db/data_migrations/*.rb`, `lib/tasks/*.rake`, `rancher/*` | Utilitários legados / ops | n/a |

---

## Resumo de Cobertura
- **Units de módulo (nível 1):** 7
- **Units de caso de uso aninhadas (nível 2):** 12
- **Total de units:** 19 pastas (`57` arquivos canônicos `requirements.md`/`design.md`/`tasks.md` + `3` `contracts.md` = `60` arquivos de unit)
- **Artefatos globais do Redator:** `3` (`openapi/weby-api-v1.yaml`, `user-stories/fluxos-principais.md`, `traceability/code-spec-matrix.md`)
- **Cobertura funcional estimada do domínio ativo:** ~94% (restante classificado como `n/a` em scripts legados de data migration e manifestos Rancher antigos).
