# Adendo 007 — Fechamento da cadeia de RCE (`settings/exec` + `eval` em `roles.permissions`)

- **Data:** 2026-12-22
- **Branch base:** `master` (`6e4b5e93a`)
- **Contexto:** incidente crítico identificado em produção com script injetado no bundle JS servido via assets externos tentando:
  1. Gravar interpolação Ruby (`#{require 'base64'; ...}`) em `roles.permissions` via `PUT /admin/roles`;
  2. Executar `POST /admin/settings/exec` com `file=manage_users` (que avaliava `eval(role.permissions || '')`);
  3. Gravar webshell em `config/initializers/zzz_pwn.rb` (`render_404` + `IO.popen(params[:c])`);
  4. Promover usuários `20642` e `20644` a `Admin` local via `POST /admin/users/create_local_admin_role` e `POST /admin/users/change_roles`.

## Correções aplicadas

1. **Remoção de `POST /admin/settings/exec`:**
   - Removida a rota em `config/routes.rb`.
   - Removido `Admin::SettingsController#exec` e a coleta de `@execs`.
   - Removida a aba `#exec` em `app/views/admin/settings/index.html.erb`.
2. **Eliminação de `eval()` em data migrations de permissões:**
   - `db/data_migrations/manage_users.rb`, `permissions.rb` e `news_events.rb` agora usam `Weby::SafeHashSerializer.parse` e `Weby::SafeHashSerializer.dump`.
3. **Allowlist estrita para `roles.permissions`:**
   - Criado `lib/weby/role_permissions_sanitizer.rb` (`Weby::RolePermissionsSanitizer.sanitize`) aceitando apenas `controllers` e `actions` presentes em `Weby::Rights.permissions` e identificadores `\A[a-z0-9_]+\z` (descartando qualquer `#{...}` ou comando injetado).
   - Aplicado em `Admin::RolesController#index` e `Sites::Admin::RolesController#index`.
4. **Endurecimento de `Sites::Admin::UsersController#create_local_admin_role`:**
   - Valida tipo de `params[:user]`, normaliza `Array(raw_ids).flatten`, usa `User.find_by(id: ...)` e evita duplicar `admin_role` (elimina o `500` por `NoMethodError`/`TypeError`).
5. **Testes:**
   - Criado `spec/lib/weby/role_permissions_sanitizer_spec.rb` (7 exemplos) e executado junto com `spec/lib/weby/safe_frame_fetcher_spec.rb` (14 exemplos): **21 exemplos, 0 falhas** com `--network none`.

## Pendências operacionais obrigatórias

- Confirmar remoção de `config/initializers/zzz_pwn.rb` e limpeza de `roles.permissions` em produção/homologação.
- Identificar o ponto de adulteração no bucket S3 / assets e republicar assets de build limpo.
- Rotacionar todas as credenciais (`SECRET_KEY_BASE`, S3/Ceph, PostgreSQL, Redis, tokens CI).
- Bloquear o domínio OAST observado e revogar/desativar contas `20642` e `20644`.
