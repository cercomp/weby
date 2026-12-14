# Resolução de Tenant (`nucleo-multissite/resolucao-de-tenant`)

> Caso de uso aninhado em `nucleo-multissite/`.

## Visão Geral
Determina, a partir do cabeçalho `Host` da requisição HTTP e das configurações globais (`Weby::Settings::Weby`), se a requisição pertence a um portal/subsite específico, a um domínio externo cadastrado ou ao domínio global (catálogo e admin geral). 🟢

## Responsabilidades
- Extrair subdomínio considerando `settings.domain`, `*.localhost` ou `tld_length` (`Weby::Subdomain.extract_subdomain`). 🟢
- Identificar domínios externos cadastrados (`ApplicationController.is_external_site?` + `find_external_site`). 🟢
- Ajustar `session_options[:tld_length]` para sessões cross-domain e redirecionar para HTTPS se `login_protocol == 'https'`. 🟢

## Regras de Negócio
- `localhost`, `127.0.0.1` e `*.localhost` nunca são tratados como domínio externo (`application_controller.rb:263`). 🟢
- O prefixo `www.` é sempre removido antes da resolução de nome/domínio (`subdomain.rb:8,10,13,23,46,61`). 🟢
- Subdomínio igual a `settings.sites_index` não casa `Weby::Subdomain` e cai no catálogo global (`subdomain.rb:30-32`). 🟢
- Se não houver subdomínio e `settings.root_site` estiver preenchido, o domínio raiz resolve para esse portal (`subdomain.rb:35`). 🟢

## Requisitos Funcionais

| ID | Requisito | Prioridade | Critério de Aceite |
|----|-----------|-----------|-------------------|
| RF-01 | Resolver subdomínio de 1 nível (`nome.dominio`) para site raiz ativo | Must | `Site.active.where(parent_id: nil).find_by_name(nome)` |
| RF-02 | Resolver subdomínio de 2 níveis (`sub.pai.dominio`) para subsite ativo | Must | Busca pai por `sites[-1]` e subsite ativo por `sites[-2]` |
| RF-03 | Resolver domínio externo (`nome.dominio.externo`) via `name` + `domain` | Must | `find_by_name_and_domain(sites[0], sites[1..-1].join('.'))` |

## Requisitos Não Funcionais

| Tipo | Requisito inferido | Evidência no código | Confiança |
|------|--------------------|---------------------|-----------|
| Segurança | Redirecionamento 301/307 para HTTPS quando autenticado e `login_protocol == 'https'` | `app/controllers/application_controller.rb:142-150` | 🟢 |

## Critérios de Aceitação

```gherkin
Dado o site ativo "cercomp" cadastrado com domínio externo "ufg.br"
Quando chega uma requisição para "www.cercomp.ufg.br"
Então "www." é removido e o tenant resolvido é o site "cercomp"

Dado uma requisição para "subsite.inexistente.localhost"
Quando Weby::Subdomain.find_site é executado
Então retorna nil e a aplicação responde 404
```

## Prioridade (MoSCoW)

| Requisito | MoSCoW | Justificativa |
|-----------|--------|---------------|
| Resolução por subdomínio e domínio externo | Must | Porta de entrada de todas as rotas do CMS |
| Suporte a `*.localhost` | Should | Essencial para desenvolvimento e E2E |

## Rastreabilidade de Código

| Arquivo | Função / Classe | Cobertura |
|---------|-----------------|-----------|
| `lib/weby/subdomain.rb` | `Weby::Subdomain` | 🟢 |
| `lib/weby/global_domain.rb` | `Weby::GlobalDomain` | 🟢 |
| `app/controllers/application_controller.rb` | `current_site`, `is_external_site?`, `set_tld_length` | 🟢 |
