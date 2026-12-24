<div align="center">

<img src="https://files.cercomp.ufg.br/weby/up/350/o/weby-logo.png" alt="Weby CMS" width="220" />

# Weby CMS

**Plataforma open source de gestão de conteúdo multisite e multidomínio.**

Desenvolvida pelo [Cercomp / UFG](https://www.cercomp.ufg.br) (Universidade Federal de Goiás) para gerenciar portais institucionais, páginas, notícias, eventos e repositórios de arquivos de forma simples, flexível e extensível.

<p>
  <a href="README.en.md"><strong>🇺🇸 Read in English</strong></a>
</p>

<p>
  <img src="https://img.shields.io/badge/Ruby-3.3.14-CC342D?style=flat-square&logo=ruby&logoColor=white" alt="Ruby 3.3.14" />
  <img src="https://img.shields.io/badge/Rails-8.1.4.1-D30001?style=flat-square&logo=rubyonrails&logoColor=white" alt="Rails 8.1.4.1" />
  <img src="https://img.shields.io/badge/PostgreSQL-13+-4169E1?style=flat-square&logo=postgresql&logoColor=white" alt="PostgreSQL" />
  <img src="https://img.shields.io/badge/Redis-7-DC382D?style=flat-square&logo=redis&logoColor=white" alt="Redis 7" />
  <img src="https://img.shields.io/badge/Docker-Compose-2496ED?style=flat-square&logo=docker&logoColor=white" alt="Docker" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--2.0-blue?style=flat-square" alt="License GPL-2.0" /></a>
</p>

<p>
  <a href="#sobre">Sobre</a> •
  <a href="#capturas-de-tela">Capturas de Tela</a> •
  <a href="#principais-funcionalidades">Funcionalidades</a> •
  <a href="#arquitetura-e-stack">Arquitetura</a> •
  <a href="#como-executar-localmente">Quickstart</a> •
  <a href="#cicd-e-docker">CI/CD & Docker</a> •
  <a href="#testes">Testes</a> •
  <a href="#documentação">Documentação</a> •
  <a href="#contribuição">Contribuição</a>
</p>

</div>

---

## Sobre

O **Weby** permite administrar múltiplos sites e domínios a partir de uma única instalação, oferecendo criação e publicação de conteúdo em tempo real sem necessidade de programação.

Seus três pilares de projeto são:

- **Simples:** interface intuitiva e interativa para editores e usuários iniciantes.
- **Flexível:** recursos avançados de layout, estilos e permissões para equipes experientes.
- **Extensível:** arquitetura modular baseada em engines Rails em `vendor/engines/*`, permitindo acoplar novas funcionalidades ao núcleo.

> Veja portais reais construídos com o Weby em **[portais.ufg.br](https://portais.ufg.br)**.

---

## Capturas de Tela

<sub>Clique em qualquer miniatura para abrir a imagem em tamanho completo.</sub>

<table>
  <tr>
    <td align="center">
      <a href="docs/images/portal.png"><img src="docs/images/portal.png" alt="Portal Weby" width="240" /></a><br />
      <sub><strong>Portal publicado</strong></sub>
    </td>
    <td align="center">
      <a href="docs/images/painel_admin.png"><img src="docs/images/painel_admin.png" alt="Painel Administrativo" width="240" /></a><br />
      <sub><strong>Painel administrativo</strong></sub>
    </td>
    <td align="center">
      <a href="docs/images/calendario.png"><img src="docs/images/calendario.png" alt="Calendário de Eventos" width="240" /></a><br />
      <sub><strong>Calendário de eventos</strong></sub>
    </td>
  </tr>
</table>

**Novo — Diagnóstico de Erros Internos (`/admin/error_logs`):**

![Diagnóstico de Erro 500 e painel Logs de Erro](docs/images/logs_erro.svg)

---

## Principais Funcionalidades

### Gestão de Conteúdo e Portais
- **Multisite e Multidomínio:** gerencie diversos portais independentes na mesma instância.
- **Páginas, menus e layouts dinâmicos:** organização visual configurável com componentes e estilos próprios.
- **Internacionalização (i18n):** suporte a múltiplos idiomas (padrão `pt-BR`).
- **Central de Ajuda integrada (`/help`):** guias de uso servidos diretamente pela aplicação (alias `/ajuda`).
- **Logs de Erro integrados (`/admin/error_logs`):** erros internos 500 geram código único correlacionado ao `request_id` (`YYMMDD-XXXXXXXX`), com botão **Copiar**, log estruturado em JSON no `stdout` (`[WEBY_500]`) e consulta direta no painel administrativo (com limpeza de registros antigos).

### Mídia, Compartilhamento e Engajamento
- **Repositórios de arquivos e álbuns:** armazenamento compatível com S3/Ceph, com geração assíncrona de ZIPs via Sidekiq e downloads diretos via URLs pré-assinadas.
- **Encurtador nativo de URLs:** links curtos em `/r/:code` com painel administrativo em `/admin/short_urls`.
- **Feed RSS/Atom (`/feed`):** publicação com cache HTTP/Redis.
- **Busca integrada:** indexação com Elasticsearch (`searchkick`) e fallback automático para o banco de dados.

### Segurança e Controle de Acesso
- **Usuários, papéis e permissões granulares:** autenticação via Devise, LDAP e Shibboleth (OmniAuth).
- **Proteção contra bots e abuso:** validação em formulários públicos, sanitização de ordenação SQL e bloqueio de crawlers em endpoints pesados.

### Engines Modulares (`vendor/engines/*`)
- **Journal** — publicação de notícias e conteúdo editorial.
- **Calendar** — calendário de eventos com filtro por intervalo de datas e exportação para Google Calendar.
- **Feedback** — coleta de sugestões e retorno dos usuários.
- **Sticker** — banners, destaques e elementos promocionais.

---

## Arquitetura e Stack

```mermaid
flowchart LR
    U[Navegador / Cliente] --> W[Weby - Rails 8.1 + Puma 8]
    W --> PG[(PostgreSQL)]
    W --> R[(Redis 7)]
    W --> ES[(Elasticsearch / Searchkick)]
    W --> S3[(Storage S3 / Ceph)]
    R --> SK[Sidekiq Worker]
    SK --> PG
    SK --> S3
```

| Camada | Tecnologia |
| :--- | :--- |
| **Linguagem & Framework** | Ruby `3.3.14` · Rails `8.1.4.1` |
| **Servidor & Jobs** | Puma `8.x` · Sidekiq `7.3` |
| **Banco & Cache** | PostgreSQL · Redis `7` |
| **Busca** | Elasticsearch · Searchkick `4.3` |
| **Armazenamento** | S3 / Ceph (`paperclip` + `aws-sdk-s3`) |
| **API Docs** | OpenAPI / Swagger (`rswag`) |
| **Testes** | RSpec `8.x` · Shoulda Matchers |
| **Autenticação** | Devise · OmniAuth Shibboleth · LDAP |

---

## Como Executar Localmente

### Pré-requisitos
- [Docker](https://www.docker.com/) e Docker Compose

### Passo a passo

1. **Clone o repositório:**
   ```bash
   git clone https://github.com/cercomp/weby.git
   cd weby
   ```

2. **Configure as variáveis de ambiente:**
   Garanta que exista um arquivo `.env` local compatível com o `docker-compose.yml` (nunca utilize credenciais de produção).

3. **Suba o ambiente de desenvolvimento:**
   ```bash
   docker compose up --build
   ```
   O serviço será disponibilizado em `http://localhost:3000` com:
   - `weby_app` (Rails server na porta `3000`)
   - `weby_worker` (Sidekiq)
   - `weby_db` (PostgreSQL 13 na porta `5432`)
   - `weby_redis` (Redis 7 na porta `6379`)

4. **Prepare o banco de dados** (em outro terminal, na primeira execução):
   ```bash
   docker compose exec weby bundle exec rails db:prepare db:seed
   ```

---

## CI/CD e Docker

### Estrutura oficial dos arquivos Docker

| Caminho | Uso |
| :--- | :--- |
| `docker-compose.yml` (raiz) | Desenvolvimento local (`weby_app`, `weby_worker`, `weby_db`, `weby_redis`) |
| `docker/Dockerfile.dev` | Imagem de desenvolvimento local (com cache de gems) |
| `docker/Dockerfile` | Build base de produção/CI (estágio `base` enxuto + runtime não-root `10001:10001`) |
| `docker/Dockerfile-gitlab` | Empacotamento final dos assets pré-compilados sobre a tag intermediária `:${CI_COMMIT_SHORT_SHA}-base` |
| `docker/docker-compose.yml` | Compose oficial de produção (usado pelo pipeline) |
| `docker/entrypoint.sh` | Script de inicialização e SSL interno opcional |

> Os arquivos legados/duplicados `Dockerfile.dev` (raiz), `docker-compose.dev.yml` (raiz) e `docker/Dockerfile-precompile` foram removidos para manter uma única estrutura oficial.

### Pipeline GitLab CI (Kaniko)

O arquivo `.gitlab-ci.yml` executa 3 estágios encadeados com foco em velocidade e segurança (sem Docker-in-Docker):

1. **`base` (Kaniko):** usa `--cache-repo` (`--cache-ttl=168h`) e isola `Gemfile`, `Gemfile.lock`, `vendor/gems/` e specs das engines antes do `bundle install`, publicando a tag intermediária `:${CI_COMMIT_SHORT_SHA}-base`.
2. **`precompile`:** roda sobre `:${CI_COMMIT_SHORT_SHA}-base`, reaproveita `tmp/cache/assets` (chave em `Gemfile.lock` + `config/initializers/assets.rb`) e evita `assets:clean` redundante quando `ASSETS_LOCAL != true`.
3. **`attach-assets` (Kaniko):** publica `:latest` e `:${CI_COMMIT_SHORT_SHA}` **apenas uma vez**, ao final do processo, evitando sobrescrita de imagem sem assets.
4. **Disparo inteligente (`rules: changes:`):** commits apenas de documentação (`README*.md`, `docs/**`, `spec/**`, `LICENSE`) não disparam rebuild completo.

- **Referência completa (PDF didático):** [relatorio_otimizacao_cicd_weby.pdf](docs/relatorio_otimizacao_cicd_weby.pdf)
- **Plano técnico:** [ci-cd-optimization-plan.md](docs/ci-cd-optimization-plan.md)
- **Baseline medida (1ª execução fria no GitLab):** `21m34s` (populando caches iniciais); execuções seguintes com cache quente têm estimativa de `~2–4 min` para commits comuns de código.

---

## Testes

Para rodar specs unitários/isolados sem depender de banco de dados ou rede externa:

```bash
docker run --rm --network none \
  -v "$(pwd)":/opt/weby \
  -v weby_bundle_cache:/usr/local/bundle \
  -w /opt/weby weby_weby:latest \
  bundle exec rspec --options /dev/null --require spec_helper --format documentation spec/lib/weby/<arquivo>_spec.rb
```

Para validar o compose de produção:

```bash
docker compose --project-directory . -f docker/docker-compose.yml config
```

---

## Depuração no VS Code (Opcional)

Adicione em `.vscode/launch.json`:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Rails server",
      "type": "Ruby",
      "request": "launch",
      "program": "${workspaceFolder}/bin/rails",
      "args": ["server", "-p", "3000", "-b", "lvh.me"]
    }
  ]
}
```

---

## Documentação

- **Especificação técnica do repositório:** diretório `_reversa_sdd/`
- **Central de Ajuda do usuário:** rota `/help` (fonte em `config/help_center/guides.yml`)
- **Site do projeto:** [weby.cercomp.ufg.br](https://weby.cercomp.ufg.br)
- **Wiki:** [github.com/cercomp/weby/wiki](https://github.com/cercomp/weby/wiki)

---

## Contribuição

1. Crie uma branch a partir da branch principal.
2. Siga o padrão **Conventional Commits** (`feat(escopo): ...`, `fix(escopo): ...`, `docs(escopo): ...`).
3. Inclua testes RSpec para novas funcionalidades ou correções.
4. Ao alterar funcionalidades voltadas ao usuário, atualize `config/help_center/guides.yml`.
5. Abra um Pull Request descrevendo o contexto e como validar a mudança.

---

## Autores e Licença

- **Autores e colaboradores:** [Lista de colaboradores](https://weby.cercomp.ufg.br/pages/67630-collaborators?locale=en) · Desenvolvido pelo Cercomp / UFG.
- **Licença:** Software Livre distribuído sob a licença **[GPL-2.0](LICENSE)**.
