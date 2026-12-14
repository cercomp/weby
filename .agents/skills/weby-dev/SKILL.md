---
name: weby-dev
description: 'Runbook operacional e de desenvolvimento do projeto Weby (Cercomp/UFG): execucao de testes RSpec isolados via Docker, validacao de compose/Puma/S3, checklist de homologacao com ASSETS_LOCAL e fluxo padrao de bugs/features com o Reversa. Use quando um desenvolvedor pedir ajuda para configurar ambiente, rodar testes, validar deploy ou seguir o padrao de contribuicao do Weby.'
license: MIT
metadata:
  framework: reversa
  project: weby
  version: "1.0.0"
---

# Weby Dev Runbook

Skill operacional enxuta para desenvolvedores do Weby trabalharem no mesmo padrao de engenharia, testes e seguranca do time Cercomp/UFG.

## 1. Preparacao de ambiente do desenvolvedor

1. Subir a stack local de desenvolvimento quando precisar de PostgreSQL e Redis:
   ```bash
   make up
   ```
2. Para permitir que os agentes do Reversa editem codigo do projeto apos os gates de aprovacao, o proprio desenvolvedor cria `.reversa/reversa-config.json` (arquivo local, ignorado pelo Git):
   ```json
   {
     "version": 1,
     "allowLegacyEdits": true,
     "allowedPaths": []
   }
   ```
3. Nunca conectar a bancos ou hosts institucionais de producao/homologacao (`*.ufg.br`, `*.cercomp.ufg.br`) nem ler arquivos de credenciais reais.

## 2. Como escolher o fluxo certo

- **Corrigir bug ou incidente de producao:**
  1. Rode `/reversa-debugger` (anota relato, evidencias e gera o registro canonico).
  2. Rode `/reversa-debugger-fix <ID>` (reproducao -> causa raiz confirmada -> `plan.html` -> Gate 1 teste vermelho -> Gate 2 correcao verde -> veredito de spec + adendo em `_reversa_sdd/addenda/` -> trava `DONE.md`).
  3. Para bug pequeno e localizado com pedido imediato de conserto, aceite a **rota expressa** oferecida pelo `/reversa-debugger`.
- **Evoluir ou criar funcionalidade:**
  1. Consulte primeiro a spec efetiva em `_reversa_sdd/` (spec original + adendos em `_reversa_sdd/addenda/`).
  2. Rode `/reversa-forward` para conduzir requisitos, plano, auditoria, implementacao e sincronizacao de spec.

## 3. Como rodar testes RSpec no Weby

### Specs isolados (rapidos, sem banco, `--network none`)

Ideal para `spec/lib/weby/*` (helpers, plugins Puma, controllers testados com `ActionDispatch::TestRequest`, views ERB):

```bash
docker run --rm --network none \
  -v "$(pwd)":/opt/weby \
  -v weby_bundle_cache:/usr/local/bundle \
  -w /opt/weby weby_weby:latest \
  bundle exec rspec --options /dev/null --require spec_helper --format documentation \
  spec/lib/weby/<spec_file>.rb
```

### Specs integrados com banco (PostgreSQL local)

```bash
docker compose -f docker-compose.dev.yml exec weby bundle exec rspec spec/requests/<spec_file>.rb
```

### Validacao de infraestrutura Docker Compose

```bash
docker compose --project-directory . -f docker/docker-compose.yml config
```

Confirme sempre que `weby` (`6G`), `worker` (`4G`), `redis` (`1G`) e `MALLOC_ARENA_MAX: "2"` aparecem corretamente no YAML renderizado.

## 4. Pontos criticos do Weby (checklist de revisao antes do commit)

- **Memoria e Puma 8:** nenhuma rota web deve carregar arquivos grandes do S3 em memoria (`URI.open` + `send_data`) nem gerar ZIPs sincronicamente quando `STORAGE_HOST` / `STORAGE_HOST_ALBUM` estiver ativo.
- **Paginacao e feeds:** respeitar `max_per_page = 100` (`Kaminari` e `Weby::ElasticQueryHelper`) e manter cache HTTP/Redis sem `Set-Cookie` em `GET /feed`.
- **Elasticsearch no Ruby 3.3:** sempre usar `Weby::ElasticQueryHelper.execute_search` (`**kwargs`) e `with_db_fallback`, com safe navigation (`&.`) em associacoes opcionais como `user`.
- **Seguranca e bots:** usar `Weby::SortSanitizer` em ordenacao dinamica, `rel="nofollow"` em links de download ou popup JS, e `403` antes de consultas SQL em endpoints bloqueados para crawlers.
- **Homologacao (`ASSETS_LOCAL`):** confirmar que `ASSETS_LOCAL=true` ou `STORAGE_*_ASSETS` esta configurado para nao sobrescrever `/assets/*` do bucket de producao.
- **Higiene de Git:** fazer commits atomicos (`fix(escopo): ...`, `feat(escopo): ...`) apenas com codigo, testes e adendos de spec (`_reversa_sdd/addenda/`), mantendo `_reversa_bugs/`, `GEMINI.md` e `.reversa/reversa-config.json` fora do repositorio.
