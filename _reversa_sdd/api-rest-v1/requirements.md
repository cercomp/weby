# API REST v1 (`api-rest-v1`)

> Módulo de topo correspondente a `api_v1` (`granularity: hybrid`).

## Visão Geral
Expõe interface HTTP/JSON sob `/api/v1` (no `GlobalDomain`, documentada em `/api-docs` via Rswag/OpenAPI 3.0.1) para provisionamento automatizado de sites, gestão remota de páginas, itens de menu e componentes, além de consultas auxiliares de idiomas, temas, agrupamentos, menus e usuários. 🟢

## Responsabilidades
- Autenticar aplicações consumidoras via `weby-api-token` e `weby-app-code` contra a tabela `apps`. 🟢
- Provisionar, consultar, atualizar e excluir portais (`Site`) de forma transacional com atribuição de gestores (`local_admin`), criação da skin ativa e seed de papéis. 🟢
- Listar/criar/atualizar `Page`, `MenuItem` e `Component`, além de listar `Locale`, `Theme`, `Grouping`, `Menu` e buscar `User` por login/email. 🟢
- Servir documentação interativa Swagger/OpenAPI em `/api-docs`. 🟢

## Regras de Negócio
- A API responde somente no domínio global (`constraints(Weby::GlobalDomain)` em `config/routes.rb:193,241-258`). 🟢
- Autenticação aceita `weby-api-token` + `weby-app-code` nos headers HTTP ou parâmetros de query (`app/controllers/api/v1/base_controller.rb:24-29`). 🟢
- `POST /api/v1/sites` exige `managers` (IDs de usuários existentes) e `theme` válido; em transação cria o site, associa `local_admin`, cria e popula a skin do tema e chama `Weby::Rights.seed_roles` (`app/controllers/api/v1/sites_controller.rb:19-28,65-88`). 🟢
- `PATCH/PUT /api/v1/sites/:id` com chave `managers` destrói todos os papéis `local_admin` atuais do site e recria com a nova lista de gestores (`sites_controller.rb:33-42`). 🟢
- `authenticate_app` **não** verifica `apps.active == true` e `authenticate_api_user` está comentado — validar com consumidores reais em `questions.md` (Q-03). 🔴

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Autenticar apps clientes por `weby-app-code` e `weby-api-token` | Must | Credenciais inválidas/ausentes retornam `401 {success: false, error: ...}` |
| RF-02 | Prover CRUD transacional de `Site` em `/api/v1/sites` | Must | Criação popula skin + gestores + papéis; falha faz rollback e retorna 403 |
| RF-03 | Expor endpoints de gestão de `pages`, `menu_items`, `components` e consultas (`locales`, `themes`, `groupings`, `menus`, `users/find`) | Must | Todos os contratos aderentes ao OpenAPI `/api-docs` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Token criptográfico gerado via `has_secure_token :api_token` | `app/models/app.rb:4` | 🟢 |
| Integridade | Provisionamento de site envolvido em `ActiveRecord::Base.transaction` | `app/controllers/api/v1/sites_controller.rb:66` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado uma requisição para GET /api/v1/sites sem headers weby-api-token e weby-app-code
Quando o controller executa authenticate_app
Então retorna HTTP 401 Unauthorized com {success: false}

Dado um App válido enviando POST /api/v1/sites com managers válidos e tema "ufg2"
Quando a transação conclui
Então o site é criado com skin ativa populada, gestores como Admin Local e papéis padrão semeados
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Autenticação App + CRUD Sites/Pages/MenuItems | Must | Interface de integração institucional |
| Documentação OpenAPI Rswag (`/api-docs`) | Should | Facilita integração e testes contratuais |
| Autenticação por usuário final (`authenticate_api_user`) | Won't | Comentado no legado (`TODO`), pendente Q-03 |

## Casos de Uso Aninhados
- [provisionamento-de-sites/](./provisionamento-de-sites/requirements.md) — Fluxo transacional de criação/atualização/exclusão de portais via API

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `app/controllers/api/v1/base_controller.rb` | `API::V1::BaseController` | 🟢 |
| `app/controllers/api/v1/sites_controller.rb` | `API::V1::SitesController` | 🟢 |
| `app/controllers/api/v1/{pages,menus,menu_items,components,users,locales,themes,groupings}_controller.rb` | Demais controllers v1 | 🟢 |
| `app/models/app.rb`, `app/serializers/*.rb` | `App`, Serializers | 🟢 |
| `swagger/v1/swagger.yaml` | Contrato OpenAPI | 🟢 |
