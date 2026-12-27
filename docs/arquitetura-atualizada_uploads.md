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
  <img src="https://img.shields.io/badge/Storage-S3%2FCeph%20%2B%20Shrine-0C9F9A?style=flat-square" alt="S3 Ceph Shrine" />
  <img src="https://img.shields.io/badge/Media-libvips%20%2B%20WebP-1E3A8A?style=flat-square" alt="libvips WebP" />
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

### Destaques da Modernização Recente (2026-12)

| Indicador / Meta | Ganho Alcançado / Projetado | Como foi obtido |
| :--- | :--- | :--- |
| **Peso médio de imagens públicas** | **`-35% a -55%`** | Conversão para **WebP** com `libvips42` em fila assíncrona |
| **Pico de RAM em lote de 100 fotos** | **`-60% a -80%`** | `libvips` + fila FIFO `4×` + `URL.createObjectURL` no navegador |
| **Tráfego binário no Puma (uploads)** | **`100% → 0%`** | Direct Upload S3/Ceph (`Weby::DirectUploadService` + `WebyUploader`) |
| **Tempo p95 de `GET repositories/:id`** | **`< 120 ms`** | Remoção de reprocessamento síncrono em `show` e `update` (metadados) |
| **Regressão de URLs `/up/:site_id/...`** | **`0` links quebrados** | Estratégia **dual-read** com `Shrine 3.6` + fallback `Paperclip` |
| **Limite real de upload e segurança** | **`20 MB` + *magic bytes*** | Allowlist MIME + `marcel` + bloqueio de extensões perigosas |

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
- **Novo sistema de uploads (Fases 0–3 concluídas):** Direct Upload S3/Ceph (`WebyUploader`), drag-and-drop acessível (`aria-live`), barra de progresso XHR real, fila FIFO `4×`, validação de *magic bytes* (`marcel`), variantes **WebP** assíncronas com `libvips`, estratégia **dual-read** (`Shrine 3.6` + `Paperclip`) e teto real de `20 MB`.
- **Governança de Mídia (`/admin/media_governance`):** uso de armazenamento por site, lixeira expirada (`> 30d`), simulação (`dry-run`), limpeza, fila de Backfill Shrine e links diretos para o site, repositório e álbuns de cada portal.
- **Galeria de álbuns aprimorada:** cards delimitados, reordenação por **drag-and-drop**, botões rápidos (**Nome**, **Tamanho**, **Data**, **Resetar**), **Tornar capa** e **Lixeira** no rodapé, além de download assíncrono em ZIP via Sidekiq e Presigned URL (`302`).
- **Encurtador nativo de URLs:** links curtos em `/r/:code` com painel administrativo em `/admin/short_urls`.
- **Feed RSS/Atom (`/feed`):** publicação com cache HTTP/Redis.
- **Busca integrada:** indexação com Elasticsearch (`searchkick`) e fallback automático para o banco de dados.
- **Integração com redes sociais (`admin/edit` → Redes Sociais):** configuração de links de compartilhamento no Twitter, Facebook e WhatsApp.

### Experiência do Painel Administrativo (`/admin`)
- **Painel Global (`/admin`):** 6 KPIs clicáveis (sites, usuários, páginas, notícias, armazenamento e erros 24h), faixa de saúde ao vivo (**PostgreSQL**, **Redis**, **libvips**, **ClamAV**, versões **Rails/Ruby**), top 5 sites por uso de disco, últimos logs de erro, atividade recente e sites recentes.
- **Temas alternativos e modo escuro:** botão **Aparência** com 4 paletas (**Cercomp**, **Oceano**, **Cerrado**, **Minimal**), modo **Claro / Escuro / Auto**, controle de largura (`1200px`, `1440px`, `100%` e slider `1000–2200px`) e preferências salvas localmente com script *zero-FOUC*.
- **Navegação ergonômica:** menu lateral com 3 modos (**Expandido**, **Somente ícones**, **Oculto** via **`Alt+B`**), redimensionável pela borda direita (`76px–380px`), `position: sticky` nativo, **Acessar site** inteligente no header/sidebar e cabeçalhos fixos em todas as tabelas.

### Segurança e Controle de Acesso
- **Usuários, papéis e permissões granulares:** autenticação via Devise, LDAP e Shibboleth (OmniAuth).
- **Proteção contra bots e abuso:** validação em formulários públicos, sanitização de ordenação SQL e bloqueio de crawlers em endpoints pesados.
- **Monitoramento e diagnóstico de erros (`/admin/error_logs`):** erros internos 500 geram código único correlacionado ao `request_id`, log estruturado em `stdout` (`[WEBY_500]`) e consulta restrita a administradores no painel.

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
| **Busca** | Elasticsearch · Searchkick `4.3` (com fallback SQL) |
| **Storage & Uploads** | S3 / Ceph (`Weby::StorageClient` + `aws-sdk-s3` + `shrine ~> 3.6` dual-read + `paperclip` legado) |
| **Processamento de Mídia** | `libvips42` / `libvips-tools` (WebP) · `marcel` (*magic bytes*) · ClamAV (opcional) |
| **Interface `/admin`** | Bootstrap `3.4` + CSS Custom Properties (`admin_appearance.scss/.js`, 4 temas, dark mode, sticky headers) |
| **API Docs** | OpenAPI / Swagger (`rswag`) |
| **Testes** | RSpec `8.x` · Shoulda Matchers · Playwright (`@smoke` / E2E) |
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

- **Versão em PDF deste documento:** [arquitetura-atualizada_uploads.pdf](arquitetura-atualizada_uploads.pdf)
- **Modernização do sistema de uploads (PDF):** [relatorio_modernizacao_uploads_weby.pdf](relatorio_modernizacao_uploads_weby.pdf)
- **Guia operacional de rollout (Shrine / libvips):** [guia-rollout-uploads.md](guia-rollout-uploads.md)
- **Otimização CI/CD (PDF):** [relatorio_otimizacao_cicd_weby.pdf](relatorio_otimizacao_cicd_weby.pdf)
- **README original:** [../README.md](../README.md) · [../docs/README.pdf](README.pdf)
- **Especificação técnica e adendos:** diretório `../_reversa_sdd/` (ver adendo [008-modernizacao-admin-temas-painel-global-e-albuns.md](../_reversa_sdd/addenda/008-modernizacao-admin-temas-painel-global-e-albuns.md))
- **Central de Ajuda do usuário:** rota `/help` (fonte em `config/help_center/guides.yml`)
- **Site do projeto:** [github.com/cercomp/weby](https://github.com/cercomp/weby)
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
