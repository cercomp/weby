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
      <a href="docs/images/portal.png"><img src="docs/images/portal.png" alt="Portal Weby" width="140" /></a><br />
      <sub><strong>Portal publicado</strong></sub>
    </td>
    <td align="center">
      <a href="docs/images/painel_admin.png"><img src="docs/images/painel_admin.png" alt="Painel Administrativo" width="140" /></a><br />
      <sub><strong>Painel administrativo</strong></sub>
    </td>
    <td align="center">
      <a href="docs/images/calendario.png"><img src="docs/images/calendario.png" alt="Calendário de Eventos" width="140" /></a><br />
      <sub><strong>Calendário de eventos</strong></sub>
    </td>
  </tr>
</table>

---

## Principais Funcionalidades

### Gestão de Conteúdo e Portais
- **Multisite e Multidomínio:** gerencie diversos portais independentes na mesma instância.
- **Páginas, menus e layouts dinâmicos:** organização visual configurável com componentes e estilos próprios.
- **Internacionalização (i18n):** suporte a múltiplos idiomas (padrão `pt-BR`).
- **Central de Ajuda integrada (`/help`):** guias de uso servidos diretamente pela aplicação (alias `/ajuda`).
- **Backup e restauração (`/admin/backups`):** geração e importação de backups de sites diretamente pelo painel administrativo.

### Mídia, Compartilhamento e Engajamento
- **Repositórios de arquivos e álbuns:** armazenamento compatível com S3/Ceph, com geração assíncrona de ZIPs via Sidekiq e downloads diretos via URLs pré-assinadas.
- **Encurtador nativo de URLs:** links curtos em `/r/:code` com painel administrativo em `/admin/short_urls`.
- **Feed RSS/Atom (`/feed`):** publicação com cache HTTP/Redis.
- **Busca integrada:** indexação com Elasticsearch (`searchkick`) e fallback automático para o banco de dados.
- **Integração com redes sociais (`admin/edit` → Redes Sociais):** configuração de links de compartilhamento no Twitter, Facebook e WhatsApp.

### Segurança e Controle de Acesso
- **Usuários, papéis e permissões granulares:** autenticação via Devise, LDAP e Shibboleth (OmniAuth).
- **Proteção contra bots e abuso:** validação em formulários públicos, sanitização de ordenação SQL e bloqueio de crawlers em endpoints pesados.
- **Monitoramento e diagnóstico de erros (`/admin/error_logs`):** erros internos 500 geram código único correlacionado ao `request_id`, log estruturado em `stdout` (`[WEBY_500]`) e consulta restrita a administradores no painel.
- **Governança de mídia (`/admin/media_governance`):** acompanhamento de uso de armazenamento por site, limpeza da lixeira expirada (com modo `dry-run`), trigger de backfill Shrine e atalhos diretos para o site, repositório de arquivos e álbuns.

### Extensões e Módulos (`vendor/engines/*` e core)
- **Notícias** (`vendor/engines/journal`) — publicação de notícias e conteúdo editorial.
- **Eventos** (`vendor/engines/calendar`) — calendário de eventos com filtro por intervalo de datas e exportação para Google Calendar.
- **Banners** (`vendor/engines/sticker`) — banners, destaques e elementos promocionais.
- **Galeria de fotos** (`core` — álbuns) — álbuns fotográficos com capa, tags e download assíncrono em ZIP.
- **Fale conosco** (`vendor/engines/feedback`) — coleta de sugestões e retorno dos usuários.

---

## Arquitetura e Stack

```mermaid
flowchart LR
    U["Navegador / WebyUploader"] -->|"1. Presign / Complete (JSON)"| W["Weby - Rails 8.1 + Puma 8"]
    U -->|"2. Direct PUT (0 bytes no Puma)"| S3[("Storage S3 / Ceph")]
    W --> PG[("PostgreSQL")]
    W --> R[("Redis 7")]
    W --> ES[("Elasticsearch / Searchkick")]
    R --> SK["Sidekiq Worker (media_processing / zip_downloads)"]
    SK --> V["libvips42 (WebP + Thumbs) / marcel / ClamAV opc."]
    SK --> PG
    SK --> S3
```

| Camada | Tecnologia |
| :--- | :--- |
| **Linguagem & Framework** | Ruby `3.3.14` · Rails `8.1.4.1` |
| **Servidor & Jobs** | Puma `8.x` · Sidekiq `7.3` (filas `media_processing`, `zip_downloads`) |
| **Banco & Cache** | PostgreSQL · Redis `7` |
| **Busca** | Elasticsearch · Searchkick `4.3` |
| **Armazenamento & Mídia** | S3 / Ceph (`Weby::StorageClient` + `aws-sdk-s3` + `shrine ~> 3.6` dual-read + `paperclip` legado) · `libvips42` (WebP) · `marcel` |
| **API Docs** | OpenAPI / Swagger (`rswag`) |
| **Testes** | RSpec `8.x` · Shoulda Matchers · Playwright |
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
| `docker/Dockerfile` | Build base de produção/CI (usa `OS_BUILDER_IMAGE` / `OS_RUNTIME_IMAGE` + runtime não-root `10001:10001`) |
| `docker/Dockerfile.os-builder` | Imagem base OS com pacotes de compilação Debian e `bundler 2.4.20` |
| `docker/Dockerfile.os-runtime` | Imagem base OS de runtime (libs, `TZ`, `MALLOC_ARENA_MAX`, usuário `weby`) |
| `docker/build-os-base.sh` | Script helper para gerar, exportar ou publicar as imagens base OS |
| `docker/Dockerfile-gitlab` | Empacotamento final dos assets pré-compilados sobre a tag intermediária `:${CI_COMMIT_SHORT_SHA}-base` |
| `docker/docker-compose.yml` | Compose oficial de produção (usado pelo pipeline) |
| `docker/entrypoint.sh` | Script de inicialização e SSL interno opcional |

- **Documentação do pipeline CI/CD (PDF didático):** [relatorio_otimizacao_cicd_weby.pdf](docs/relatorio_otimizacao_cicd_weby.pdf)
- **Plano técnico:** [ci-cd-optimization-plan.md](docs/ci-cd-optimization-plan.md)
- **Imagens base OS e rollback:** [os-base-images.md](docs/os-base-images.md)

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

- **Relatório de mudanças `develop` vs `master` (Markdown):** [docs/relatorio-mudancas-develop-vs-master.md](docs/relatorio-mudancas-develop-vs-master.md) — documento vivo e sucinto das funcionalidades exclusivas da `develop` (94 commits / 70 sem merges), migrations pendentes e checklist de merge.
- **Relatório de mudanças `develop` vs `master` (PDF):** [docs/relatorio-mudancas-develop-vs-master.pdf](docs/relatorio-mudancas-develop-vs-master.pdf) — versão executiva em A4 (2 páginas) para acompanhamento até o merge na `master`.
- **Documentação de APIs e Endpoints (Markdown):** [docs/documentacao-api-weby.md](docs/documentacao-api-weby.md) — guia vivo dos endpoints (API REST v1, OpenAPI/Swagger, encurtador `/r/*`, uploads diretos S3 e rotas internas/engines), exemplos `curl`/JS/Python/Ruby, painel `/admin/apis` e checklist de evolução.
- **Documentação de APIs e Endpoints (PDF):** [docs/documentacao-api-weby.pdf](docs/documentacao-api-weby.pdf) — versão executiva em A4 (4 páginas) com diagrama Direct-to-S3 e catálogo completo.
- **Manual da marca Weby CMS (Markdown):** [docs/manual-da-marca-weby.md](docs/manual-da-marca-weby.md) — conceito (círculo central integrando os sites UFG), catálogo de SVGs, paleta oficial (`#0067AC` + `#0B2D4D`) e regras de uso.
- **Manual da marca Weby CMS (PDF):** [docs/manual-da-marca-weby.pdf](docs/manual-da-marca-weby.pdf) — versão executiva em A4 (2 páginas) pronta para apresentação e compartilhamento.
- **Arquitetura atualizada e uploads (Markdown):** [docs/arquitetura-atualizada_uploads.md](docs/arquitetura-atualizada_uploads.md) — visão geral consolidada com stack, ganhos (ex.: `-35% a -55%` no peso médio de imagens com WebP) e novidades do `/admin`.
- **Arquitetura atualizada e uploads (PDF):** [docs/arquitetura-atualizada_uploads.pdf](docs/arquitetura-atualizada_uploads.pdf) — versão executiva em A4 (2 páginas) com diagrama vetorial da nova arquitetura.
- **Relatório de modernização de uploads (PDF):** [docs/relatorio_modernizacao_uploads_weby.pdf](docs/relatorio_modernizacao_uploads_weby.pdf) — diagnóstico técnico, fases 0–3 e KPIs.
- **Guia operacional de rollout (Shrine / libvips):** [docs/guia-rollout-uploads.md](docs/guia-rollout-uploads.md) — migrate, backfill, CORS S3 e política de lixeira.
- **Relatório de otimização do pipeline CI/CD (PDF):** [docs/relatorio_otimizacao_cicd_weby.pdf](docs/relatorio_otimizacao_cicd_weby.pdf) · [plano técnico](docs/ci-cd-optimization-plan.md) · [imagens base OS](docs/os-base-images.md).
- **Especificação técnica e adendos:** diretório [_reversa_sdd/](_reversa_sdd/) (ver adendo [008-modernizacao-admin-temas-painel-global-e-albuns.md](_reversa_sdd/addenda/008-modernizacao-admin-temas-painel-global-e-albuns.md) — temas, dark mode, painel global `/admin`, governança de mídia, álbuns e paginação AJAX).
- **Central de Ajuda do usuário:** rota `/help` (fonte em [config/help_center/guides.yml](config/help_center/guides.yml)).
- **README em PDF:** [docs/README.pdf](docs/README.pdf).
- **Site do projeto:** [github.com/cercomp/weby](https://github.com/cercomp/weby)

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
