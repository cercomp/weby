# Adendo: Resolução das Dívidas Técnicas do Weby

> Feature: `001-resolucao-dividas-tecnicas`
> Data: `2026-12-05`
> Cenário: `legado`

## Vigência

Vigente desde 2026-12-05.
Superado pela re-extração de 2026-12-08.

## Resumo da entrega

Esta entrega remediou integralmente as dívidas técnicas **DT-01 a DT-06** do Weby (segurança crítica, concorrência multi-thread sob Puma e defeitos funcionais), mantendo compatibilidade retroativa com dados e contratos existentes e deixando DT-07, DT-08 e DT-09 explicitamente fora de escopo. Foram concluídas **44 de 44 ações** (`T001`–`T044`) com 0 falhas.

## Impacto por artefato da extração

| Artefato | Seção | Tipo de impacto | Delta |
|----------|-------|-----------------|-------|
| `_reversa_sdd/architecture.md` | `#1-visao-arquitetural-geral` | `componente-novo` | Foram adicionados quatro utilitários internos em `lib/weby/` (`Weby::SafeHashSerializer`, `Weby::SortSanitizer`, `Weby::ImportContext`, `Weby::Current`) e a rake task opcional `weby:serialization:migrate_to_json` (ver `legacy-impact.md`). |
| `_reversa_sdd/architecture.md` | `#4-registro-consolidado-de-dividas-tecnicas-e-riscos-arquiteturais` | `regra-alterada` | As dívidas **DT-01, DT-02, DT-03, DT-05 e DT-06** foram integralmente remediadas e **DT-04** teve a atualização de gestores tornada atômica mantendo `authenticate_app` inalterado por decisão de compatibilidade; **DT-07, DT-08 e DT-09** permanecem abertas. |
| `_reversa_sdd/data-dictionary.md` | `#skins-styles-components` | `delta-de-dados` | `skins.variables` e `components.settings` mantêm tipo `text`, mas passam a ser gravadas em JSON canônico e lidas sem `eval()` via `Weby::SafeHashSerializer` (retrocompatível com Ruby Hash legado via AST `Ripper.sexp`). |
| `_reversa_sdd/data-dictionary.md` | `#roles-roles_users-auth_sources-user_login_histories-simple_captcha_data` | `delta-de-dados` | `roles.permissions` mantém o sentinela `'Admin'` para administradores locais, grava demais papéis em JSON canônico e lê formatos novos e legados sem `eval()` via `Weby::SafeHashSerializer`. |
| `_reversa_sdd/data-dictionary.md` | `#5-extensoes-rails-engines` | `delta-de-dados` | `calendar_events.sync_fields` passa a ser lida via `YAML.safe_load` restrito a array de strings, e `Extension.import` passou a verificar duplicidade apenas dentro do `site_id` destino. |
| `_reversa_sdd/permissions.md` | `#3-pontos-de-atencao-de-seguranca-em-permissoes` | `regra-alterada` | O risco de `eval()` na leitura de `Role#permissions_hash` e nas gravações de `RolesController` / `Weby::Rights.seed_roles` foi eliminado com `Weby::SafeHashSerializer`. |
| `_reversa_sdd/code-analysis.md` | `#principais-achados-criticos-seguranca-e-divida-tecnica` | `delta-de-contrato-externo` | `POST /count/:model/:id` (`ApplicationController#count_click`) deixou de executar `constantize` arbitrário e aceita somente `CLICKABLE_MODELS` (`'banner' => Sticker::Banner`) com ID numérico, respondendo `400 Bad Request` para entradas inválidas. |
| `_reversa_sdd/code-analysis.md` | `#principais-achados-criticos-seguranca-e-divida-tecnica` | `delta-de-contrato-externo` | As ordenações parametrizadas em `Page.get_pages_db`, `Sites::AlbumsController#get_albums`, `Journal::News.get_news_db`, `Calendar::Event.get_events_db` e nas 4 lixeiras administrativas passaram a validar coluna e direção via `Weby::SortSanitizer` com fallback seguro. |
| `_reversa_sdd/domain.md` | `#21-multi-tenancy-e-visibilidade` | `regra-alterada` | A resolução de portal (`Weby::Subdomain`), o cache de requisição (`Weby::Cache.request`) e a importação de backups (`BackupsController#import`) operam agora com estado isolado por requisição (`request.env`, `Weby::Current`, `Weby::ImportContext`), sem `@site_domain`, `@ritems` nem `CONVAR`. |
| `_reversa_sdd/domain.md` | `#22-autenticacao-contas-e-seguranca` | `regra-alterada` | O fluxo de descoberta de e-mail LDAP (RN-09) corrigiu `mail.match` para `ldap_email.match?` com `Regexp.escape`, e o provisionamento federado Shibboleth passou a gerar senhas internas com `"A#{SecureRandom.hex(32)}"`. |
| `_reversa_sdd/api-rest-v1/provisionamento-de-sites/design.md` | `#riscos-e-lacunas` | `delta-de-contrato-externo` | `PATCH/PUT /api/v1/sites/:id` passou a executar validação de `managers`, atualização de `local_admin` e `site.update` dentro de `ActiveRecord::Base.transaction` com rollback integral em erro, preservando `authenticate_app` inalterado. |
| `_reversa_sdd/nucleo-multissite/design.md` | `#estado-interno` | `regra-alterada` | O estado global mutável (`@site_domain`, `@ritems` e `Import::Application::CONVAR`) foi substituído por `Weby::Current` e `Weby::ImportContext`, eliminando vazamento entre threads concorrentes no Puma; views de compartilhamento, `MenuAccessibilityComponent`, boot de extensões e `statistics.index.js` tiveram `eval()` removido. |
| `_reversa_sdd/inventory.md` | `#6-cobertura-de-testes` | `regra-nova` | Foram adicionados e atualizados 16 arquivos de specs RSpec cobrindo `SafeHashSerializer`, `SortSanitizer`, `ImportContext`, concorrência de `Subdomain`, `count_click`, ordenação segura, rollback atômico da API v1, `Extension.import`, LDAP, Shibboleth e `Calendar::Event`. |

## Regras sob vigilância

Watch items criados em `_reversa_forward/001-resolucao-dividas-tecnicas/regression-watch.md`:

- `W001`, `W002`, `W003`, `W004`, `W005`, `W006`

## Fontes

- `_reversa_forward/001-resolucao-dividas-tecnicas/requirements.md`
- `_reversa_forward/001-resolucao-dividas-tecnicas/roadmap.md`
- `_reversa_forward/001-resolucao-dividas-tecnicas/actions.md`
- `_reversa_forward/001-resolucao-dividas-tecnicas/progress.jsonl`
- `_reversa_forward/001-resolucao-dividas-tecnicas/legacy-impact.md`
- `_reversa_forward/001-resolucao-dividas-tecnicas/regression-watch.md`
