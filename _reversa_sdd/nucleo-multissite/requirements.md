# Núcleo Multi-Site (`nucleo-multissite`)

> Módulo de topo correspondente a `multisite_core` (`granularity: hybrid`).

## Visão Geral
Gerencia o ciclo de vida dos portais institucionais (`Site` e subsites), a resolução multi-tenant por subdomínio ou domínio externo, a camada de apresentação (`Skin`, `Style`), a auditoria estruturada de alterações (`ActivityRecord`), o buffer de visualizações em Redis (`ViewsSyncService`) e o backup/importação de sites. 🟢

## Responsabilidades
- Resolver o tenant (`@site`) para cada requisição HTTP com base no host (subdomínio de 1 ou 2 níveis, domínio externo ou `root_site`). 🟢
- Gerenciar configurações globais (`Setting`), idiomas (`Locale`), agrupamentos de catálogo (`Grouping`), notificações globais (`Notification`) e modo de manutenção. 🟢
- Orquestrar skins ativas, cores customizadas e folhas CSS próprias ou seguidas entre portais do mesmo tema. 🟢
- Registrar trilha de auditoria (`ActivityRecord`) com diff JSONB (antes/depois) para operações administrativas. 🟢
- Contabilizar acessos públicos de forma escalável via Redis Hash com sincronização periódica em PostgreSQL. 🟢
- Exportar e importar dados e arquivos de um site em JSON/XML + ZIP. 🟢

## Regras de Negócio
- Todo `Site` exige `name`, `title`, `per_page` válidos e ao menos um `Locale` associado (`app/models/site.rb:53-59`). 🟢
- `Site#name` é único por `parent_id` e restrito a `[a-z0-9_-]` (`app/models/site.rb:55`). 🟢
- Somente sites com `status == 'active'` são resolvidos pelo roteador público (`lib/weby/subdomain.rb:51-64`). 🟢
- Antes de destruir um site, todos os estilos seguidos por outros sites são copiados para os seguidores (`app/models/site.rb:44-47`). 🟢
- `Style` não pode seguir estilo do próprio site nem seguir estilo que já seja seguidor (`app/models/style.rb:89-94`). 🟢
- `maintenance_mode == 'true'` bloqueia o painel administrativo para todos os usuários exceto `is_admin == true` (`app/controllers/application_controller.rb:513-517`). 🟢
- A contagem de visualizações ignora admin, respostas != 200, bots e XHR (exceto `@album_photo`), sincronizando com PostgreSQL a cada 5 minutos (`app/controllers/application_controller.rb:204-237`, `lib/weby/views_sync_service.rb`). 🟢
- A tabela histórica `views` não recebe novos registros em `count_view`; estatísticas granulares estão desativadas (`application_controller.rb:205`) — validar futuro em `questions.md` (Q-02). 🔴

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Resolver subdomínios, subsites e domínios externos para o `Site` ativo correspondente | Must | Requisições para `sub.portal.dominio` ou domínio externo carregam `@site` correto; inexistente retorna 404 |
| RF-02 | Gerenciar skins ativas, variáveis de cor e estilos CSS (próprios e seguidos) por site | Must | Alterar skin/estilo reflete no layout público; destruir site preserva CSS dos seguidores |
| RF-03 | Gravar `ActivityRecord` com diff JSONB de alterações administrativas (model, i18ns e joins) | Must | Edição de recurso gera registro com `[antes, depois]` sem expor senhas/tokens |
| RF-04 | Acumular visualizações em Redis e sincronizar em PostgreSQL via Sidekiq com fallback DB | Must | Acessos públicos incrementam Redis e `SyncViewsJob` persiste em `view_count` sem perder incrementos concorrentes |
| RF-05 | Exportar e importar backup completo de um site (JSON/XML + arquivos) | Should | Download ZIP contém metadados + repositório; importação recria entidades remapeando IDs |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Performance | Cache de menus globais do site por 30 minutos (`site:<id>:global_menus:<ts>`) | `app/controllers/application_controller.rb:420` | 🟢 |
| Performance | Buffer de visualizações em pipeline Redis com flush periódico a cada 5 min | `lib/weby/views_sync_service.rb:6,52` | 🟢 |
| Disponibilidade | Fallback síncrono para PostgreSQL quando Redis está indisponível | `app/controllers/application_controller.rb:229-235` | 🟢 |
| Segurança | Filtro de campos sensíveis (`IGNORED_ATTRIBUTES`) no diff de auditoria | `app/models/activity_record.rb:68-82` | 🟢 |
| Segurança | Redirecionamento automático para HTTPS quando `login_protocol == 'https'` | `app/controllers/application_controller.rb:142-150` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado um site ativo "portal" com subsite ativo "pos" cadastrado no domínio padrão
Quando um visitante acessa "https://pos.portal.ufg.br/"
Então o sistema resolve @site para o subsite "pos", renderiza sua skin ativa e incrementa o contador de visualizações

Dado que um site está com status "inactive"
Quando um visitante acessa o subdomínio desse site
Então o sistema não casa o tenant ativo e retorna HTTP 404
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Resolução multi-tenant e `ApplicationController` | Must | Executado em 100% das requisições da plataforma |
| Skins, estilos e auditoria `ActivityRecord` | Must | Base visual e de compliance de todos os portais |
| Buffer Redis de visualizações (`ViewsSyncService`) | Must | Protege PostgreSQL contra contenção de locks |
| Backup e importação XML/JSON | Should | Recurso administrativo de migração pontual |
| Estatísticas granulares via tabela `views` | Won't | Comentado no código (`Stats are off for now`), pendente Q-02 |

## Casos de Uso Aninhados
- [resolucao-de-tenant/](./resolucao-de-tenant/requirements.md) — Resolução de subdomínio, domínio externo, locale e contexto global
- [backup-e-importacao/](./backup-e-importacao/requirements.md) — Exportação ZIP (S3/local) e importação de portais

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/models/site.rb` | `Site` | 🟢 |
| `app/models/skin.rb` | `Skin` | 🟢 |
| `app/models/style.rb` | `Style` | 🟢 |
| `app/models/activity_record.rb` | `ActivityRecord` | 🟢 |
| `app/controllers/application_controller.rb` | `ApplicationController` | 🟢 |
| `lib/weby/subdomain.rb` | `Weby::Subdomain` | 🟢 |
| `lib/weby/views_sync_service.rb` | `Weby::ViewsSyncService` | 🟢 |
| `app/controllers/sites/admin/backups_controller.rb` | `Sites::Admin::BackupsController` | 🟢 |
