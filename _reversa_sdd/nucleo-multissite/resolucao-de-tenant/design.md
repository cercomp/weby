# Resolução de Tenant, Design Técnico

## Interface

| Símbolo | Assinatura | Retorno | Observação |
|---------|-----------|---------|------------|
| `Weby::Subdomain.extract_subdomain` | `(request, settings)` | `String` | Remove `settings.domain`, `.localhost` e `www.` |
| `Weby::Subdomain.matches?` | `(request)` | `Boolean` | Usado como constraint em `config/routes.rb:4` |
| `Weby::Subdomain.find_site` | `(domain = nil)` | `Site \| nil` | Suporta 1 ou 2 segmentos |
| `Weby::Subdomain.find_external_site` | `(domain = nil)` | `Site \| nil` | `sites[0]` como `name`, restante como `domain` |

## Fluxo Principal
1. `config/routes.rb:4` invoca `Weby::Subdomain.matches?(request)`. 🟢
2. Se `ApplicationController.is_external_site?(request)` for verdadeiro, captura `request.host` sem `www.` e retorna `true`. 🟢
3. Caso contrário, `extract_subdomain` extrai o subdomínio; se vazio, checa `settings.root_site`. 🟢
4. No controller, `current_site` memoiza `@current_site` buscando via `find_external_site` ou `find_site`. 🟢

## Fluxos Alternativos
- **Subdomínio com > 2 níveis:** `find_site` retorna `nil` (`site if [1, 2].include? sites.length`). 🟢
- **Domínio global (`sites_index` ou raiz sem `root_site`):** cai em `constraints(Weby::GlobalDomain)` servindo catálogo, `/admin` global e `/api/v1`. 🟢

## Dependências
- `Weby::Settings::Weby` (`domain`, `tld_length`, `sites_index`, `root_site`, `login_protocol`). 🟢
- `Site` model (`active`, `subsites`). 🟢

## Decisões de Design Identificadas

| Decisão | Evidência no código | Confiança |
|---------|---------------------|-----------|
| Roteamento baseado em Rails route constraints | `config/routes.rb:4,193` | 🟢 |
| Isolamento de `localhost` para evitar falso domínio externo | `app/controllers/application_controller.rb:263` | 🟢 |

## Estado Interno
- Variável de classe `@site_domain` em `Weby::Subdomain` (recomendado substituir por atributo por request em `request.env`). 🟡

## Observabilidade
- Requisições sem site resolvido disparam `render_404` (`errors/404`). 🟢

## Riscos e Lacunas
- 🟡 `@site_domain` em nível de classe pode sofrer race condition sob concorrência alta de threads Puma quando múltiplos tenants respondem simultaneamente.
