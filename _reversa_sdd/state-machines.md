# Máquinas de Estado — Weby

> Gerado pelo **Detetive** (Reversa v1.3.6) em `2026-12-05`
> Escala de confiança: 🟢 CONFIRMADO | 🟡 INFERIDO

---

## 1. Notícia (`Journal::News`) — 🟢 CONFIRMADO

Campos de estado: `status` (`draft`, `review`, `published`), `date_begin_at`, `date_end_at`, `deleted_at` (`Trashable`), `journal_news_sites.front`.

```mermaid
stateDiagram-v2
    [*] --> Draft : "create (status = draft)"
    [*] --> Review : "create (status = review)"
    [*] --> Published : "create (status = published, date_begin_at <= now)"
    [*] --> Scheduled : "create (status = published, date_begin_at > now)"

    Draft --> Review : "submeter para revisao"
    Draft --> Published : "toggle_publish / publish (data <= now)"
    Draft --> Scheduled : "publish (date_begin_at > now)"
    Review --> Draft : "devolver rascunho"
    Review --> Published : "aprovar e publicar (data <= now)"
    Review --> Scheduled : "aprovar com agendamento futuro"
    Scheduled --> Published : "relogio atinge date_begin_at"
    Published --> Draft : "toggle_publish / despublicar"

    Draft --> Trashed : "destroy (seta deleted_at)"
    Review --> Trashed : "destroy (seta deleted_at)"
    Published --> Trashed : "destroy (seta deleted_at)"
    Scheduled --> Trashed : "destroy (seta deleted_at)"

    Trashed --> Draft : "recover (limpa deleted_at, mantem status anterior)"
    Trashed --> [*] : "purge / empty_bin (exclusao permanente)"
```

---

## 2. Página (`Page`) e Repositório (`Repository`) — 🟢 CONFIRMADO

Campos de estado: `publish` (`true`/`false`, apenas em `Page`) e `deleted_at` (`Trashable`, em ambos).

```mermaid
stateDiagram-v2
    [*] --> Unpublished : "create (publish = false)"
    [*] --> Published : "create (publish = true)"

    Unpublished --> Published : "toggle / update (publish = true)"
    Published --> Unpublished : "toggle / update (publish = false)"

    Unpublished --> Trashed : "destroy (deleted_at = now)"
    Published --> Trashed : "destroy (deleted_at = now)"

    Trashed --> Unpublished : "recover (restaura estado anterior)"
    Trashed --> Published : "recover (restaura estado anterior)"
    Trashed --> [*] : "purge / empty_bin"
```

---

## 3. Portal (`Site`) — 🟢 CONFIRMADO

Campo de estado: `status` (`active` / `inactive`).

```mermaid
stateDiagram-v2
    [*] --> Active : "create (default status = active)"
    Active --> Inactive : "toggle_is_active (admin/sites#toggle)"
    Inactive --> Active : "toggle_is_active (admin/sites#toggle)"
    Active --> [*] : "destroy (copia styles para seguidores antes)"
    Inactive --> [*] : "destroy (copia styles para seguidores antes)"
```

---

## 4. Geração Assíncrona de ZIP de Álbum (`Weby::AlbumZipService`) — 🟢 CONFIRMADO

Estado armazenado em Redis (`weby:album_zip:<site>:<album>:<version>`, TTL 24h; falha TTL 5m) + existência física do objeto no S3/local.

```mermaid
stateDiagram-v2
    [*] --> Idle : "nenhum cache para a versao atual"
    Idle --> Processing : "POST prepare_download (adquire lock Redis NX EX 600 + enfileira GenerateAlbumZipJob)"
    Idle --> Ready : "cache ja existe no S3 ou tmp/album_zips"
    Processing --> Ready : "worker finaliza upload S3 / copia local (status TTL 24h)"
    Processing --> Failed : "erro apos retries ou album sem arquivos (status TTL 5m)"
    Failed --> Processing : "nova tentativa do usuario apos expiracao/liberacao do lock"
    Ready --> Idle : "edicao no album ou foto altera version (invalida chave automaticamente)"
```

---

## 5. Conta de Usuário (`User` — Devise + LDAP/Shibboleth) — 🟢 CONFIRMADO

Campos: `confirmed_at`, `locked_at`, `failed_attempts`, vínculo em `auth_sources`.

```mermaid
stateDiagram-v2
    [*] --> Unconfirmed : "signup local (Devise confirmable)"
    [*] --> Active : "provisionamento LDAP (new_user) ou Shibboleth (confirmed_at = now)"
    Unconfirmed --> Active : "confirmacao de e-mail ou admin#toggle"
    Active --> Locked : "excesso de failed_attempts (Devise lockable)"
    Locked --> Active : "unlock_token ou desbloqueio admin"
    Active --> LinkedExternal : "vinculo AuthSource (ldap ou shibboleth)"
    LinkedExternal --> Active : "admin destroy_auth_source"
```

---

## 6. Assinatura de Newsletter (`Journal::Newsletter`) e Mensagem de Feedback (`Feedback::Message`) — 🟢 CONFIRMADO

- **Newsletter (`confirm`):** `Pending (confirm = false, token gerado)` → `Confirmed (confirm = true via token)` → `Unsubscribed (destroy)`.
- **Feedback Message (`read_status`):** `Unread (read_status = false)` → `Read (read_status = true ao abrir show)` → `Deleted (destroy)`.
