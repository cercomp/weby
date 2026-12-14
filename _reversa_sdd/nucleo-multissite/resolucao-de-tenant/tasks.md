# Resolução de Tenant, Tarefas de Implementação

## Pré-requisitos
- [ ] Tabela `sites` com índices em `parent_id` e `status`
- [ ] Configurações globais `domain`, `tld_length`, `root_site`, `sites_index` acessíveis

## Tarefas
- [ ] T-01, Extrair lógica de resolução de host para objeto stateless por requisição (eliminando `@site_domain` de classe)
  - Origem no legado: `lib/weby/subdomain.rb:17-65`
  - Critério de pronto: `matches?` e `current_site` operam apenas sobre `request`, seguros sob Puma multi-thread
  - Confiança: 🟢

- [ ] T-02, Implementar ajuste de cookie `tld_length` e redirect HTTPS condicional (`should_be_ssl?`)
  - Origem no legado: `app/controllers/application_controller.rb:134-150`
  - Critério de pronto: Sessão persiste em domínios externos e força HTTPS quando configurado
  - Confiança: 🟢

## Tarefas de Teste
- [ ] TT-01, Testar subdomínio simples, subsite (2 níveis), domínio externo, `www.` e `*.localhost`
- [ ] TT-02, Testar subdomínio de 3 níveis e site inativo retornando 404

## Ordem Sugerida
1. T-01 → T-02 → TT-01/TT-02

## Lacunas Pendentes (🔴)
Nenhuma lacuna aberta para este caso de uso.
