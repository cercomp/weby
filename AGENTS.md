# Weby: Guia de Engenharia, Segurança e Fluxo Reversa

> Documento compartilhado do repositório Weby (Cercomp / UFG). Lido automaticamente por Antigravity, Codex, Claude Code, Cursor e Gemini CLI.

## 1. Diretrizes de Segurança e Privacidade (Inequívocas)

1. **Proibição absoluta de acesso a bancos de produção ou homologação remota:** nunca conectar ou executar queries/scripts (`psql`, `rails runner`, `ruby`, `python`, `curl`, etc.) contra IPs ou hosts institucionais (`*.ufg.br`, `*.cercomp.ufg.br`, `200.137.*`) nem bases institucionais.
2. **Proibição de leitura de credenciais ou dumps reais:** nunca ler, exibir ou incluir no contexto arquivos como `.env.production`, `application-prod.properties`, `config/master.key`, `*.dump`, `*.sql` com `INSERT` de dados reais ou `.csv` exportados de produção.
3. **Desenvolvimento e testes 100% locais:** usar exclusivamente containers locais, `--network none` (para specs unitários/isolados) ou dados sintéticos/factories.
4. **Você tem permissão para acessar o conteúdo do site weby.cercomp.ufg.br para coletar dados para construção do menu de ajuda da ferramente /help.

## 2. Arquitetura e Padrões Técnicos do Weby

- **Stack:** Ruby `3.3.14`, Rails `8.1.4.1`, Puma `8.1.x`, Sidekiq `7.3`, Redis `7`, PostgreSQL, Elasticsearch `8` (`searchkick`) e S3/Ceph (`paperclip` + `aws-sdk-s3`).
- **Engines locais:** módulos como `journal`, `calendar`, `feedback` e `sticker` vivem em `vendor/engines/*`.
- **Especificação efetiva:** a documentação viva do sistema está em `_reversa_sdd/` (módulos, ADRs e adendos em `_reversa_sdd/addenda/`). Nunca edite specs originais; registre deltas em adendos versionados.
- **Guardrails obrigatórios já estabelecidos (não regredir):**
  - **Runtime e memória:** `docker/docker-compose.yml` impõe limites de memória (`weby` 6G, `worker` 4G, `redis` 1G) e `MALLOC_ARENA_MAX=2`; `config/puma.rb` ativa o plugin nativo `worker_memory_monitor` (reciclagem rolling por RSS).
  - **Storage S3 sem RAM no Puma:** downloads de álbuns ZIP rodam de forma assíncrona via Sidekiq (`Weby::AlbumZipService`) com TTL de 1 dia e limpeza de obsoletos; downloads de fotos S3 (`Sites::AlbumPhotosController#download`) redirecionam via S3 Presigned URL (`302`), nunca via `URI.open` / `send_data`.
  - **Paginação, busca e `/feed`:** `Pagy::DEFAULT[:limit_max] = 100` (`Weby::Pagination::MAX_PER_PAGE = 100` em `config/initializers/pagy.rb`) e `Weby::ElasticQueryHelper::MAX_PER_PAGE = 100`; consultas Elasticsearch usam `Weby::ElasticQueryHelper.with_db_fallback` e `**kwargs` no Ruby 3.3; `GET /feed` limita a 20 itens, omite `Set-Cookie` e usa cache HTTP/Redis (`race_condition_ttl`).
  - **Proteção contra bots e segurança:** ordenação SQL via `Weby::SortSanitizer`; formulários públicos protegidos por `Weby::FormGuard`; endpoints de download de álbuns/fotos bloqueiam crawlers com `403` e links HTML usam `rel="nofollow"`.
  - **Calendário de eventos e compartilhamento nativo:** `GET /calendar` filtra obrigatoriamente por sobreposição de datas (`MAX_CALENDAR_RANGE_DAYS = 93`, `MAX_CALENDAR_EVENTS = 500`, suporte a intervalo de dias e botão Google Calendar); compartilhamento estilo YouTube + encurtador nativo (`/r/:code`, `POST /r/shorten` com CSRF + bloqueio de bots + whitelist canônica `/p`, `/n`, `/e`, `/a` e painel `/admin/short_urls`).
  - **Homologação e assets:** `ASSETS_LOCAL=true` ou `STORAGE_*_ASSETS` isola assets estáticos sem sobrescrever o bucket de produção.
  - **Central de Ajuda integrada (`/help`):** a fonte única de verdade dos guias do usuário vive em `config/help_center/guides.yml` (servida por `HelpController#index`, com alias `/ajuda` e usada por padrão pelo link `? Ajuda` na `_webybar` e layouts quando `current_settings.help_site` está vazio). Sempre que uma funcionalidade voltada ao usuário for criada ou alterada, atualize `config/help_center/guides.yml` (e a lista `changelog`) no mesmo commit/PR e valide `spec/requests/help_spec.rb`.

## 3. Como Rodar Testes e Validações Localmente

- **Specs rápidos isolados (sem banco de dados, `--network none`):**
  ```bash
  docker run --rm --network none \
    -v "$(pwd)":/opt/weby \
    -v weby_bundle_cache:/usr/local/bundle \
    -w /opt/weby weby_weby:latest \
    bundle exec rspec --options /dev/null --require spec_helper --format documentation spec/lib/weby/<arquivo>_spec.rb
  ```
- **Validar Docker Compose de produção:**
  ```bash
  docker compose --project-directory . -f docker/docker-compose.yml config
  ```
- **Commits:** usar commits atômicos no padrão Conventional Commits (`fix(escopo): ...`, `feat(escopo): ...`, `perf(escopo): ...`), incluindo testes de reprodução e regressão. Não incluir artefatos locais ignorados (`.reversa/reversa-config.json`, `GEMINI.md`, `_reversa_bugs/`).

## 4. Fluxo Reversa (Desenvolvimento Assistido por IA)

Use o fluxo adequado no chat:

- `/reversa-debugger` (registrar bug/incidente) -> `/reversa-debugger-fix <ID>` (reprodução, causa raiz, `plan.html`, Gate 1 vermelho, Gate 2 verde, veredito de spec, adendo e trava `DONE.md`)
- `/reversa-forward` (evoluir ou implementar nova feature a partir das specs em `_reversa_sdd/`)
- `/reversa` (reextrair e atualizar a documentação do sistema em `_reversa_sdd/`)
- `/reversa-docs` (gerar mini-site HTML da documentação)
- `/impeccable` (auditoria, design e polimento de interface front-end)
- `/weby-dev` (runbook operacional específico do Weby: testes, deploy, homologação e diagnóstico)
- `/reversa-agents-help` (consultar o catálogo completo de agentes)

### Comportamento ao ativar `reversa`

Quando o usuário digitar `/reversa` ou `reversa` sozinho em uma mensagem:

1. Ative o skill `reversa` disponível em `.agents/skills/reversa/SKILL.md`
2. Leia o `SKILL.md` na íntegra e siga exatamente as instruções do Reversa

### Onboarding do desenvolvedor (liberação local de edição)

Por segurança, `.reversa/reversa-config.json` é local de cada máquina (fica no `.gitignore`). Para permitir que o agente aplique correções no código após aprovação dos gates, cada desenvolvedor cria manualmente `.reversa/reversa-config.json`:

```json
{
  "version": 1,
  "allowLegacyEdits": true,
  "allowedPaths": []
}
```

## 5. Regra Não-Negociável de Escrita (Reversa)

Por padrão, nunca apague, modifique ou sobrescreva arquivos pré-existentes do projeto legado: o Reversa escreve apenas em `.reversa/`, `_reversa_sdd/`, `_reversa_docs/`, `_reversa_forward/`, `_reversa_bugs/` e `_reversa_refactor/`. A única exceção é a política configurável abaixo, controlada exclusivamente pelo usuário.

Antes de criar, modificar ou apagar qualquer arquivo fora das pastas próprias do Reversa, leia `.reversa/reversa-config.json` e obedeça ao resultado:

- Arquivo ausente, JSON inválido ou campo com tipo errado: trate como `allowLegacyEdits: false` (falha segura, nenhuma escrita fora das pastas do Reversa).
- `allowLegacyEdits: false`: recuse a escrita, informando o caminho recusado, o estado atual da config e o que o usuário deve editar para liberar.
- `allowLegacyEdits: true` com `allowedPaths` não vazio: escreva apenas em caminhos que casem com algum glob da lista (globs relativos à raiz do projeto, com `/`, suportando `*` e `**`).
- `allowLegacyEdits: true` com `allowedPaths` vazio ou ausente: projeto liberado; avise uma vez por sessão que a liberação é irrestrita.

Nunca crie nem edite `.reversa/reversa-config.json` por iniciativa própria: pedido na conversa não é liberação implícita, alterações nesse arquivo são ato exclusivo do usuário.
