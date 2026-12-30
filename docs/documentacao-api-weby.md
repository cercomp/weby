# Documentação de APIs do Weby CMS

> **Versão do documento:** `1.2.0` · **Última atualização:** `2026-12-30`  
> **Fonte viva de rotas:** [`lib/weby/api_catalog.rb`](../lib/weby/api_catalog.rb) (`Weby::APICatalog`) · **Painel administrativo:** `/admin/apis` · **OpenAPI 3.0.1:** [`swagger/v1/swagger.yaml`](../swagger/v1/swagger.yaml) (`/api-docs`)

Este guia consolida **todos os 53 endpoints** expostos pelo Weby CMS (API REST v1, documentação OpenAPI, encurtador nativo de URLs, uploads diretos S3 e rotas internas/engines), com exemplos práticos, regras de autenticação, tratamento de erros e **governança para evolução contínua**.

---

## 1. Visão Geral e Escopos

| Categoria | Qtd. | Escopo predominante | Autenticação |
| :--- | :---: | :--- | :--- |
| **API REST v1 (Global)** | **13** | Global (`Weby::GlobalDomain`) | 2 públicos + 11 `App Token` |
| **API REST v1 (Site interno)** | **8** | Subdomínio (`/api/v1/:site_id/...`) | 4 públicos + 4 `App Token` |
| **Documentação (Swagger/OpenAPI)** | **2** | Global | Público |
| **Encurtador de URLs (`/r/*`)** | **4** | Subdomínio (site) | Público (CSRF + Bot Guard) / Sessão |
| **Uploads & Mídia (S3 / Álbuns)** | **8** | Subdomínio (site) | Sessão / Público (Bot Guard) |
| **Internas & Engines** | **18** | Subdomínio (15) / Global (3) | Público / Sessão / Admin |
| **Total Catalogado** | **53** | **Global: 18 · Subdomínio: 35** | — |

### Ambientes / Base URL

- **Desenvolvimento local:** `http://lvh.me:3000` (global) e `http://<subdominio>.lvh.me:3000` (portal).
- **Homologação / Produção:** usar a URL base configurada para a instância (ex.: `https://portais.ufg.br`).

> **Regra de segurança:** nunca versione tokens reais em repositórios públicos ou cole credenciais de produção em logs/chamados. Use variáveis de ambiente (`$WEBY_BASE_URL`, `$WEBY_APP_CODE`, `$WEBY_API_TOKEN`).

---

## 2. Autenticação e Gestão de Tokens (`App`)

### 2.1 Como funciona o `App Token`

Os endpoints privados da API REST v1 herdam de `API::V1::BaseController`, que valida o aplicativo via `authenticate_app`:

- **Headers recomendados:**
  - `weby-app-code: <codigo-do-app>`
  - `weby-api-token: <api-token>`
- **Alternativa por query string (evite em logs):**
  - `weby_app_code` e `weby_api_token`
- **Falha de autenticação (`401 Unauthorized`):**
  ```json
  {
    "success": false,
    "error": "App inválido ou não autorizado"
  }
  ```

### 2.2 Onde gerenciar tokens

- **Inline em `/admin/apis#tokens-app`** (administradores globais):
  - Criar novo `App` (`name` + `code`) gerando `api_token` automaticamente (`has_secure_token :api_token`).
  - Revelar/ocultar token mascarado, copiar token ou snippet de headers HTTP.
  - Rotacionar (`POST /admin/apis/apps/:app_id/regenerate_token`) ou excluir (`DELETE /admin/apis/apps/:app_id`) com registro de auditoria (`record_activity`).
  - Atalho **Testar** para abrir o testador rápido client-side já autenticado com o App escolhido.
- **Tela dedicada:** `/admin/apps`.

### 2.3 Outros modelos de autenticação

| Tipo | Onde se aplica | Observação |
| :--- | :--- | :--- |
| **Público** | `/api`, `/api/v1`, `/api-docs`, `/feed`, `/calendar`, `/banners`, `/search`, `check_slug`, `/help/context`, `/sitemap.xml`, `/robots.txt` | Sem login; sujeitos a cache e limites de paginação. |
| **Público (CSRF + Bot Guard)** | `POST /r/shorten` | Exige token CSRF válido e bloqueia crawlers (`403`). |
| **Público (Bot Guard)** | Download de fotos/álbuns (`/a/:id/...`) | Bloqueia crawlers (`403`); links HTML devem usar `rel="nofollow"`. |
| **Sessão / Permissão** | `/admin/uploads/*`, `/admin/short_urls/*`, `/admin/news/*` (rascunho/publicação) | Requer usuário autenticado com papel/permissão no site. |
| **Admin** | `/admin/apis`, `/admin/users/search` (global) | Exclusivo para administradores globais (`is_admin`). |

---

## 3. Paginação, Erros e Padrões de Resposta

- **Paginação padrão (`api_defaults`):** `per_page = 25`, teto global imposto pelo **Pagy** (`Pagy::DEFAULT[:limit_max] = 100` / `Weby::Pagination::MAX_PER_PAGE = 100` em `config/initializers/pagy.rb`).
- **Metadados (`build_meta`):** listas paginadas retornam `meta: { total, next }`.
- **CSRF:** a API REST v1 (`API::APIController`) dispensa CSRF (`skip_before_action :verify_authenticity_token`). Endpoints web/internos exigem `X-CSRF-Token`.

| Status HTTP | Significado | Formato típico |
| :---: | :--- | :--- |
| `200 OK` | Sucesso | JSON do recurso / lista + `meta` |
| `302 Found` | Redirecionamento | `/r/:code` (`no-store`) e download de foto (S3 Presigned URL) |
| `401 Unauthorized` | `weby-app-code` / `weby-api-token` ausente ou inválido | `{"success": false, "error": "..."}` |
| `403 Forbidden` | Crawler bloqueado ou sem permissão | Erro de acesso / Bot Guard |
| `404 Not Found` | Registro não encontrado | `{"error": "...", "message": "..."}` |
| `422 Unprocessable Entity` | Validação falhou | Detalhes dos campos inválidos |
| `500 Internal Server Error` | Erro inesperado | `{"error": "<Classe> <mensagem>"}` (em produção) |

---

## 4. API REST v1 — Referência e Exemplos

### 4.1 Descoberta e Documentação (Públicos)

| Método | Rota | Controller | Descrição |
| :--- | :--- | :--- | :--- |
| `GET` | `/api-docs` | `Rswag::Ui::Engine` | Interface interativa Swagger UI |
| `GET` | `/api-docs/v1/swagger.yaml` | `Rswag::Api::Engine` | Especificação OpenAPI 3.0.1 |
| `GET` | `/api` | `api/api#root` | Retorna versões disponíveis (`v1`) |
| `GET` | `/api/v1` | `api/v1/base#root` | Índice com caminhos dos recursos v1 |

```bash
# Descobrir versões e índice da API v1
curl -sS "$WEBY_BASE_URL/api" | jq
curl -sS "$WEBY_BASE_URL/api/v1" | jq
```

### 4.2 Sites (`/api/v1/sites`)

| Método | Rota | Descrição |
| :--- | :--- | :--- |
| `GET` | `/api/v1/sites` | Lista sites ativos (query opcional: `search`) |
| `GET` | `/api/v1/sites/:id` | Detalha um site (usuários e admins locais) |
| `POST` | `/api/v1/sites` | Cria site com `theme`, `managers` e `site` |
| `PATCH/PUT` | `/api/v1/sites/:id` | Atualiza site e opcionalmente substitui `managers` |
| `DELETE` | `/api/v1/sites/:id` | Remove definitivamente o site (`unscoped_destroy!`) |

```bash
# Listar sites com filtro
curl -sS "$WEBY_BASE_URL/api/v1/sites?search=cercomp" \
  -H "weby-app-code: $WEBY_APP_CODE" \
  -H "weby-api-token: $WEBY_API_TOKEN" \
  -H "Accept: application/json"

# Criar site
curl -sS -X POST "$WEBY_BASE_URL/api/v1/sites" \
  -H "weby-app-code: $WEBY_APP_CODE" \
  -H "weby-api-token: $WEBY_API_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "managers": [12, 34],
    "theme": "ufg",
    "site": {
      "name": "novo-portal",
      "title": "Novo Portal Institucional",
      "locale_id": [1],
      "parent_id": null
    }
  }'
```

### 4.3 Páginas (`/api/v1/:site_id/pages` — Subdomínio)

| Método | Rota | Auth | Descrição |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/:site_id/pages` | **Público** | Lista páginas publicadas (`publish: true`) do site |
| `GET` | `/api/v1/:site_id/pages/:id` | **Público** | Detalha página publicada isolada pelo `site_id` (com `i18ns`) |
| `POST` | `/api/v1/:site_id/pages` | **App Token** | Cria página (`site_id` preenchido pela URL se ausente no body) |
| `PATCH/PUT` | `/api/v1/:site_id/pages/:id` | **App Token** | Atualiza atributos, anexos e traduções (isolado pelo `site_id`) |

```bash
# Listar páginas publicadas do site 1 (público)
curl -sS "http://demo.lvh.me:3000/api/v1/1/pages"

# Criar página multilíngue no site 1 (App Token)
curl -sS -X POST "http://demo.lvh.me:3000/api/v1/1/pages" \
  -H "weby-app-code: $WEBY_APP_CODE" \
  -H "weby-api-token: $WEBY_API_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "user": 12,
    "publish": true,
    "i18ns_attributes": [
      {
        "locale_id": 1,
        "title": "Apresentação",
        "description": "Resumo institucional",
        "text": "<p>Conteúdo HTML da página.</p>"
      }
    ]
  }'
```

### 4.4 Menus e Itens de Menu (`/api/v1/:site_id/menus`, `/api/v1/:site_id/menu_items` — Subdomínio)

| Método | Rota | Auth | Descrição |
| :--- | :--- | :--- | :--- |
| `GET` | `/api/v1/:site_id/menus` | **Público** | Lista os menus do site |
| `GET` | `/api/v1/:site_id/menu_items/:id` | **Público** | Lista itens publicados de um menu (`:id` = ID do menu) |
| `POST` | `/api/v1/:site_id/menu_items` | **App Token** | Cria item (`menu_id`, `publish`, `parent_id`, `url`, `new_tab`, `i18ns_attributes`) |
| `PATCH/PUT` | `/api/v1/:site_id/menu_items/:id` | **App Token** | Atualiza publicação, destino ou traduções (isolado pelo `site_id`) |

```bash
# Listar menus do site 1 e itens do menu 5 (públicos)
curl -sS "http://demo.lvh.me:3000/api/v1/1/menus"
curl -sS "http://demo.lvh.me:3000/api/v1/1/menu_items/5"

# Criar item de menu no site 1 (App Token)
curl -sS -X POST "http://demo.lvh.me:3000/api/v1/1/menu_items" \
  -H "weby-app-code: $WEBY_APP_CODE" \
  -H "weby-api-token: $WEBY_API_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "menu_id": 5,
    "parent_id": 0,
    "url": "/p/apresentacao",
    "publish": true,
    "new_tab": false,
    "i18ns_attributes": [
      { "locale_id": 1, "title": "Apresentação", "description": "Ir para apresentação" }
    ]
  }'
```

### 4.5 Componentes, Usuários e Metadados

| Método | Rota | Descrição |
| :--- | :--- | :--- |
| `GET` | `/api/v1/components` | Lista componentes raiz da skin ativa (query: `id` = ID do site) |
| `PATCH/PUT` | `/api/v1/components/:id` | Alterna `publish` do componente |
| `GET` | `/api/v1/users/find` | Localiza usuário por `email` ou `login` |
| `GET` | `/api/v1/locales` | Lista idiomas cadastrados |
| `GET` | `/api/v1/themes` | Lista temas públicos |
| `GET` | `/api/v1/groupings` | Lista agrupamentos institucionais |

```bash
# Buscar usuário por login ou e-mail
curl -sS "$WEBY_BASE_URL/api/v1/users/find?email=usuario@exemplo.local" \
  -H "weby-app-code: $WEBY_APP_CODE" \
  -H "weby-api-token: $WEBY_API_TOKEN"

# Publicar/ocultar componente
curl -sS -X PUT "$WEBY_BASE_URL/api/v1/components/42" \
  -H "weby-app-code: $WEBY_APP_CODE" \
  -H "weby-api-token: $WEBY_API_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"publish": true}'
```

### 4.6 Exemplos em JavaScript (`fetch`), Python (`requests`) e Ruby (`Net::HTTP`)

#### JavaScript (Node 18+ / Browser same-origin)
```js
const resp = await fetch(`${process.env.WEBY_BASE_URL}/api/v1/sites?search=ufg`, {
  headers: {
    'Accept': 'application/json',
    'weby-app-code': process.env.WEBY_APP_CODE,
    'weby-api-token': process.env.WEBY_API_TOKEN
  }
});
if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
const data = await resp.json();
console.log(data);
```

#### Python (`requests`)
```python
import os, requests

base_url = os.environ["WEBY_BASE_URL"]
headers = {
    "Accept": "application/json",
    "weby-app-code": os.environ["WEBY_APP_CODE"],
    "weby-api-token": os.environ["WEBY_API_TOKEN"],
}
r = requests.get(f"{base_url}/api/v1/pages", params={"id_site": 10}, headers=headers, timeout=15)
r.raise_for_status()
print(r.json())
```

#### Ruby (`Net::HTTP`)
```ruby
require 'net/http'
require 'json'

uri = URI("#{ENV['WEBY_BASE_URL']}/api/v1/themes")
req = Net::HTTP::Get.new(uri)
req['Accept'] = 'application/json'
req['weby-app-code'] = ENV['WEBY_APP_CODE']
req['weby-api-token'] = ENV['WEBY_API_TOKEN']

res = Net::HTTP.start(uri.hostname, uri.port, use_ssl: uri.scheme == 'https') { |http| http.request(req) }
puts JSON.pretty_generate(JSON.parse(res.body))
```

---

## 5. Encurtador de URLs (`/r/*` e admin do site)

> **Por que o prefixo `/r/`?** Significa *redirect* e segue a convenção de rotas curtas de 1 letra do Weby (`/p/` páginas, `/n/` notícias, `/e/` eventos, `/a/` álbuns, `/r/` redirecionamentos). Além de manter o link curto, o namespace evita colisão com rotas da raiz (`/admin`, `/api`, `/search`, `/feed`), facilita regras de proxy/CDN e `Cache-Control: no-store`, e simplifica o bloqueio de loops (`/r/<code>`).

| Método | Rota | Auth | Formato | Descrição |
| :--- | :--- | :--- | :--- | :--- |
| `POST` | `/r/shorten` | Público (CSRF + Bot Guard) | JSON | Gera/reutiliza link curto para `/p`, `/n`, `/e`, `/a`, `/events`, `/news`, `/pages`, `/albums` |
| `GET` | `/r/:code` | Público | 302 | Registra clique (ignora bots) e redireciona com `Cache-Control: no-store` |
| `POST` | `/admin/short_urls/quick_create` | Sessão / Permissão | JSON | Criação rápida no painel do site |
| `PUT` | `/admin/short_urls/:id/toggle` | Sessão / Permissão | HTML/JSON | Ativa ou desativa um link curto |

```bash
# Encurtar URL canônica (em sessão com CSRF válido)
curl -sS -X POST "https://portal.exemplo.local/r/shorten" \
  -H "Content-Type: application/json" \
  -H "X-CSRF-Token: $CSRF_TOKEN" \
  -d '{"url": "/n/edital-2026"}'
```

---

## 6. Uploads Diretos S3 & Mídia (Álbuns)

O envio de arquivos grandes utiliza **Direct-to-S3** (0 bytes em memória no Puma) e downloads de álbuns rodam de forma assíncrona via Sidekiq:

| Método | Rota | Auth | Formato | Descrição |
| :--- | :--- | :--- | :--- | :--- |
| `POST` | `/admin/uploads/presign` | Sessão / Permissão | JSON | Gera URL pré-assinada (`PUT`) para envio direto ao S3 |
| `POST` | `/admin/uploads/complete` | Sessão / Permissão | JSON | Valida integridade, tamanho e escopo do objeto enviado |
| `POST` | `/admin/uploads/multipart_init` | Sessão / Permissão | JSON | Inicia upload multipart no S3 |
| `POST` | `/admin/uploads/multipart_complete` | Sessão / Permissão | JSON | Finaliza e valida upload multipart |
| `GET` | `/a/:album_id/album_photos/:id/download` | Público (Bot Guard) | 302 | Redireciona para S3 Presigned URL (sem usar RAM do Puma) |
| `POST` | `/a/:album_id/album_photos/:id/register_view` | Público | JSON | Incrementa visualizações da foto |
| `POST` | `/a/:id/prepare_download` | Público (Bot Guard) | JSON | Enfileira geração de ZIP via Sidekiq (TTL de 1 dia) |
| `GET` | `/a/:id/download_status` | Público (Bot Guard) | JSON | Consulta progresso e link do ZIP pronto |

```mermaid
sequenceDiagram
    participant C as Navegador / WebyUploader
    participant W as Weby (Rails)
    participant S3 as Storage S3 / Ceph
    participant SK as Sidekiq Worker

    C->>W: POST /admin/uploads/presign
    W-->>C: { upload_url, key, headers }
    C->>S3: PUT upload_url (bytes direto ao S3)
    S3-->>C: 200 OK (ETag)
    C->>W: POST /admin/uploads/complete
    W->>SK: Enfileira processamento (WebP / thumbs)
    W-->>C: 200 OK (registro criado)
```

---

## 7. Rotas Internas & Engines

| Método | Rota | Escopo | Auth | Descrição |
| :--- | :--- | :--- | :--- | :--- |
| `GET` | `/banners` | Subdomínio | Público | Banners publicados (engine `Sticker`, JSON) |
| `GET` | `/feed` | Subdomínio | Público | Feed RSS (máx. 20 itens, cache HTTP/Redis, sem `Set-Cookie`) |
| `GET` | `/calendar` | Subdomínio | Público | Eventos por sobreposição de datas (`MAX_CALENDAR_RANGE_DAYS = 93`, `MAX_CALENDAR_EVENTS = 500`) |
| `POST` | `/count/:model/:id` | Subdomínio | Público | Registra cliques em itens públicos |
| `GET` | `/search` | Subdomínio | Público | Busca Elasticsearch com fallback automático para BD |
| `GET` | `/p/check_slug` | Subdomínio | Público | Disponibilidade de slug de páginas |
| `GET` | `/n/check_slug` | Subdomínio | Público | Disponibilidade de slug de notícias (`Journal`) |
| `GET` | `/e/check_slug` | Subdomínio | Público | Disponibilidade de slug de eventos (`Calendar`) |
| `GET` | `/a/check_slug` | Subdomínio | Público | Disponibilidade de slug de álbuns |
| `GET` | `/admin/users/search` | Global | Admin | Autocomplete global de usuários |
| `GET` | `/admin/users/search` | Subdomínio | Sessão / Permissão | Autocomplete de usuários no site |
| `POST/PATCH` | `/admin/news/update_draft` | Subdomínio | Sessão / Permissão | Auto-save de rascunho de notícia |
| `POST` | `/admin/news/restore_draft` | Subdomínio | Sessão / Permissão | Restaura rascunho salvo de notícia |
| `PATCH/PUT` | `/admin/news/:id/toggle_publish` | Subdomínio | Sessão / Permissão | Publica/despublica notícia |
| `GET` | `/admin/events/:id/available_sites_for_share` | Subdomínio | Sessão / Permissão | Portais elegíveis para compartilhamento de evento |
| `GET` | `/help/context` | Global | Público | Ajuda contextual da Central de Ajuda (`/help`) |
| `GET` | `/sitemap.xml` | Subdomínio | Público | Sitemap XML para indexação |
| `GET` | `/robots.txt` | Global | Público | Diretivas para crawlers |

---

## 8. Painéis Administrativos `/admin/apis` (Global vs. Site Interno)

A partir da versão `1.2.0`, o catálogo de APIs é exibido de forma separada conforme o escopo de execução:

- **Painel Global (`/admin/apis` no domínio principal — 18 endpoints):**
  - Exibe apenas rotas `scope: 'Global'` (`2` Documentação OpenAPI/Swagger, `13` API REST v1 e `3` rotas globais: `/admin/users/search`, `/help/context`, `/robots.txt`).
  - A aba **Apps & Tokens** (`?tab=apps`) é a **primeira aba** do menu (antes de *Todas*), concentrando a gestão inline de tokens `App`. O item redundante *Sistemas* foi removido do menu lateral global.
  - Oferece filtros por categoria, autenticação, método HTTP e busca textual, exportação **JSON / CSV** e **testador rápido** same-origin (**Copiar cURL**, **Limpar retorno** e limpeza automática ao fechar).
- **Painel do Site Interno (`/admin/apis` em cada subdomínio — 35 endpoints):**
  - Exibe apenas rotas `scope: 'Subdomínio'` (`8` API REST v1 em `/api/v1/:site_id/...`, `4` Encurtador de URLs, `8` Uploads & Mídia e `15` Internas & Engines do site), já interpolando o `site_id` real do portal nas rotas exibidas e exportadas.
  - Oferece os mesmos filtros, exportação **JSON / CSV** (com slug do site no nome do arquivo), **Copiar rota** e **testador rápido** no host do próprio portal.

---

## 9. Governança e Manutenção Contínua (Checklist de Evolução)

Sempre que **qualquer endpoint** for criado, alterado, depreciado ou removido no Weby, execute este checklist no **mesmo commit/PR**:

1. **Catálogo vivo:** atualize [`lib/weby/api_catalog.rb`](../lib/weby/api_catalog.rb) (`Weby::APICatalog::ENDPOINTS`) e valide `spec/lib/weby/api_catalog_spec.rb`.
2. **OpenAPI / Swagger:** se for endpoint da API REST v1, atualize [`swagger/v1/swagger.yaml`](../swagger/v1/swagger.yaml).
3. **Documentação escrita:** atualize este arquivo (`docs/documentacao-api-weby.md`) e registre a mudança no **Changelog** abaixo.
4. **Versão PDF:** regenere [`docs/documentacao-api-weby.pdf`](documentacao-api-weby.pdf) mantendo o padrão A4 1:1.
5. **Central de Ajuda:** se houver impacto para administradores/editores, atualize `config/help_center/guides.yml` e valide `spec/requests/help_spec.rb`.

### Changelog da Documentação

| Data | Versão | Alteração |
| :--- | :---: | :--- |
| `2026-12-30` | `1.2.0` | Rotas de `pages`, `menus` e `menu_items` movidas para `/api/v1/:site_id/...` no escopo de subdomínio (`GET` públicos e `POST`/`PATCH`/`PUT` com `App Token`), incluindo `GET /api/v1/:site_id/menu_items/:id`. Nova divisão **Global (18)** vs. **Subdomínio (35)**. Aba **Apps & Tokens** movida para primeira posição em `/admin/apis` global e item *Sistemas* removido da barra lateral. |
| `2026-12-30` | `1.1.0` | Separação do painel `/admin/apis` em dois escopos: **Global** (26 endpoints) e **Site Interno / Subdomínio** (27 endpoints via `Sites::Admin::ApisController`). Atualizados os recursos do testador rápido (busca inteligente de `site_id`/`id_site`/`id`, botão **Limpar retorno**, limpeza ao fechar e **Copiar cURL** compatível com modal Bootstrap). |
| `2026-12-30` | `1.0.2` | Corrigida referência de paginação de Kaminari para Pagy (`Pagy::DEFAULT[:limit_max] = 100` / `Weby::Pagination::MAX_PER_PAGE = 100`). |
| `2026-12-30` | `1.0.1` | Adicionada explicação do prefixo `/r/` (*redirect*) na seção 5 e regenerado PDF. |
| `2026-12-30` | `1.0.0` | Publicação inicial consolidando os 53 endpoints (`Weby::APICatalog`), exemplos `curl`/JS/Python/Ruby, fluxo Direct-to-S3, painel `/admin/apis` (exportação JSON/CSV, testador rápido, gestão inline de tokens) e checklist de evolução contínua. |
