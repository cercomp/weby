# Registro de Lacunas Pendentes — Weby

> Gerado pelo **Revisor** (Reversa v1.3.6) em `2026-12-08` (re-extração consolidada)
> Consolida as lacunas 🔴 remanescentes após a absorção das features `001`, `002`, `003` e do bug `BUG-20261208-K4M9`.

---

| ID | Pergunta | Units Afetadas | Descrição da Lacuna | Por que não foi determinável pelo código |
|----|----------|----------------|---------------------|------------------------------------------|
| **GAP-01** | `questions.md#pergunta-1` | `extensoes-e-engines/` | Status oficial da engine `acadufg` | `vendor/engines/acadufg/init.rb` está comentado; pode ser ativada por `Gemfile-ext` não versionado no repo |
| **GAP-02** | `questions.md#pergunta-2` | `nucleo-multissite/` | Futuro da tabela `views` e estatísticas detalhadas | Comentário `Stats are off for now` em `application_controller.rb:205`, mas controller `statistics` e tabela permanecem |
| **GAP-03** | `questions.md#pergunta-3` | `api-rest-v1/`, `api-rest-v1/provisionamento-de-sites/` | Consumidores reais da API v1 e enforcement de `apps.active` | Depende de inventário externo de sistemas clientes e estado real da tabela `apps` em produção |
| **GAP-04** | `questions.md#pergunta-4` | `galeria-de-albuns/`, `galeria-de-albuns/download-zip-assincrono/` | ~~Expiração/lifecycle de ZIPs antigos~~ (**Resolvida em 2026-12-05/07**, features `002` e `003`) | Encerrada: limpeza por edição/exclusão (`CleanupAlbumZipCacheJob`) e expiração por idade com TTL 1 dia (`PurgeExpiredAlbumZipCachesJob`) agora vivem na aplicação |
| **GAP-05** | `questions.md#pergunta-5` | `autenticacao-e-rbac/` | Existência de contas Authlogic legadas sem migração (parte `eval()` já resolvida em `001` via `Weby::SafeHashSerializer`) | Depende de verificação direta na base de produção sobre hashes Authlogic remanescentes |
