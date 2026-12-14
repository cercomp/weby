# Plano de Exploração — weby

> Criado pelo Reversa em 2026-12-05 | Re-extração consolidada em 2026-12-08 (9/9 watch items verdes, 4 adendos reconciliados, `_reversa_docs/` regenerado)
> Marque cada tarefa com ✅ quando concluída.
> Você pode editar este plano antes de iniciar: adicione, remova ou reordene tarefas conforme necessário.

---

## Fase 1: Reconhecimento 🔍

- [x] ✅ **Scout** — Mapeamento de estrutura de pastas e tecnologias
- [x] ✅ **Scout** — Análise de dependências e gerenciadores de pacotes
- [x] ✅ **Scout** — Identificação de entry points, CI/CD e configurações

## Decisão de organização das specs 🗂️

> Granularidade decidida em modo autônomo (`specs_choice = auto`): **`hybrid`** (módulo na raiz, casos de uso/componentes aninhados), persistida em `.reversa/config.toml` (`[specs]`).

## Fase 2: Escavação 🏗️

> Expandida automaticamente pelo Reversa com os 7 módulos identificados pelo Scout.

- [x] ✅ **Arqueólogo** — Módulo `multisite_core` (multi-tenancy, Site, Skin/Style, Backups, Stats, ActivityRecord, Views, Notifications)
- [x] ✅ **Arqueólogo** — Módulo `auth_rbac` (User, Devise, LDAP, Shibboleth, AuthSource, Role, Rights, Profiles)
- [x] ✅ **Arqueólogo** — Módulo `cms_pages_menus` (Page, Menu, MenuItem, Repository, ContentI18n, Searchkick, Components e Themes)
- [x] ✅ **Arqueólogo** — Módulo `albums_gallery` (Album, AlbumPhoto, AlbumTag, ZIP assíncrono, ViewsSync, Paperclip S3/local, Masonry/Lightbox)
- [x] ✅ **Arqueólogo** — Módulo `api_v1` (API REST v1, Serializers, autenticação App/token, OpenAPI/Rswag)
- [x] ✅ **Arqueólogo** — Módulo `extensions_engines` (Extension, Weby::Extension e 5 Rails Engines: journal, calendar, feedback, sticker, acadufg)
- [x] ✅ **Arqueólogo** — Módulo `infra_assets_pipeline` (Initializers, AssetSync/ASSETS_LOCAL, Redis/Sidekiq, Docker, GitLab CI/Kaniko)

## Fase 3: Interpretação 🧠

- [x] ✅ **Detetive** — Arqueologia Git e ADRs retroativos
- [x] ✅ **Detetive** — Regras de negócio implícitas e máquinas de estado
- [x] ✅ **Detetive** — Matriz de permissões (RBAC/ACL)
- [x] ✅ **Arquiteto** — Diagramas C4 (Contexto, Containers, Componentes)
- [x] ✅ **Arquiteto** — ERD completo e integrações externas
- [x] ✅ **Arquiteto** — Spec Impact Matrix

## Fase 4: Geração 📝

- [x] ✅ **Redator** — Specs SDD por componente
- [x] ✅ **Redator** — OpenAPI (se aplicável)
- [x] ✅ **Redator** — User Stories (se aplicável)
- [x] ✅ **Redator** — Code/Spec Matrix

## Fase 5: Revisão ✅

- [x] ✅ **Revisor** — Revisão cruzada de specs
- [x] ✅ **Revisor** — Resolução de lacunas com o usuário
- [x] ✅ **Revisor** — Relatório de confiança final

---

## Agentes Independentes

> Execute estes agentes quando os recursos estiverem disponíveis — podem rodar em qualquer fase.

- [ ] **Visor** — Análise de interface via screenshots
- [ ] **Data Master** — Análise completa do banco de dados
- [ ] **Design System** — Extração de tokens de design
- [ ] **Tracer** — Análise dinâmica (requer sistema acessível)

---

## Próximo passo

Após o Time de Descoberta concluir e o `_reversa_sdd/` estar populado, você pode disparar um dos fluxos seguintes:

- `/reversa-migrate`: orquestrador do **Time de Migração** (Paradigm Advisor → Curator → Strategist → Designer → Screen Translator → Inspector). Gera as specs do sistema novo. Saída em `_reversa_sdd/migration/` e `_reversa_sdd/screens/`.
- `/reversa-reconstructor`: gera plano bottom-up para reimplementar o software a partir das specs do legado (uma tarefa por sessão).
