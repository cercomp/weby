# User Stories — Fluxos Principais do Weby

> Gerado pelo **Redator** (Reversa v1.3.6) em `2026-12-05`
> Derivadas dos módulos, fluxos de código e 10 specs E2E (`e2e/specs/01..10`) — 🟢 CONFIRMADO

---

## US-01 — Acesso Multi-Portal e Catálogo Institucional
**Como** visitante da comunidade universitária,
**quero** navegar pelo catálogo de portais e acessar qualquer subdomínio, subsite ou domínio próprio de uma unidade da UFG,
**para** encontrar páginas, notícias, eventos e álbuns da unidade desejada.
- **Units relacionadas:** `nucleo-multissite/`, `nucleo-multissite/resolucao-de-tenant/`
- **E2E de referência:** `e2e/specs/02_catalog_and_navigation.spec.js` 🟢

## US-02 — Autenticação Institucional (Local, LDAP e Shibboleth/CAFe)
**Como** servidor ou gestor de portal,
**quero** autenticar com meu login/e-mail local, credencial LDAP institucional ou SSO CAFe/Shibboleth,
**para** acessar o painel administrativo dos sites onde possuo papel atribuído.
- **Units relacionadas:** `autenticacao-e-rbac/`, `autenticacao-e-rbac/login-ldap-e-shibboleth/`
- **E2E de referência:** `e2e/specs/01_authentication.spec.js` 🟢

## US-03 — Administração de Usuários e Papéis RBAC Multi-Tenant
**Como** superadministrador ou gestor de um portal,
**quero** criar papéis com permissões granulares e vincular usuários a cada site (podendo restringir troca de tema),
**para** delegar a edição editorial com segurança entre diferentes unidades.
- **Units relacionadas:** `autenticacao-e-rbac/controle-de-permissoes/`
- **E2E de referência:** `e2e/specs/03_admin_users_and_roles.spec.js` 🟢

## US-04 — Publicação, Agendamento e Compartilhamento de Notícias
**Como** redator ou editor-chefe,
**quero** redigir notícias multilíngues em rascunho/revisão, agendar data de publicação/expiração na capa e compartilhá-las com outros portais da rede,
**para** divulgar comunicados no momento exato sem duplicar conteúdo.
- **Units relacionadas:** `extensoes-e-engines/noticias-e-newsletters/`
- **E2E de referência:** `e2e/specs/04_site_admin_news.spec.js`, `10_activity_records_and_news_scheduling.spec.js` 🟢

## US-05 — Gestão Editorial de Páginas, Menus, Temas e Biblioteca de Mídia
**Como** editor de portal,
**quero** criar páginas multilíngues, enviar/recortar arquivos no repositório, organizar menus hierárquicos e compor componentes no tema ativo,
**para** manter o portal institucional atualizado, acessível e organizado.
- **Units relacionadas:** `cms-paginas-e-menus/`, `cms-paginas-e-menus/gestao-de-paginas-e-busca/`, `cms-paginas-e-menus/menus-componentes-e-repositorio/`
- **E2E de referência:** `e2e/specs/05_site_admin_pages.spec.js`, `06_repositories_upload.spec.js`, `08_menus_and_theme.spec.js` 🟢

## US-06 — Exploração de Álbuns Fotográficos e Download ZIP Assíncrono
**Como** visitante de um álbum fotográfico,
**quero** visualizar as fotos em grade Masonry e Lightbox contínuo (com contagem real de visualizações por foto) e baixar o álbum completo em `.zip`,
**para** consumir e arquivar registros fotográficos de eventos sem esperar travamentos do servidor.
- **Units relacionadas:** `galeria-de-albuns/`, `galeria-de-albuns/download-zip-assincrono/`, `galeria-de-albuns/visualizacoes-e-lightbox/`
- **E2E de referência:** `e2e/specs/07_albums_and_photos.spec.js` 🟢

## US-07 — Agenda de Eventos, Banners e Fale Conosco
**Como** editor de unidade,
**quero** divulgar eventos integrados ao calendário, publicar banners com vigência e receber mensagens categorizadas via Fale Conosco protegido por captcha,
**para** ampliar o relacionamento do portal com a comunidade.
- **Units relacionadas:** `extensoes-e-engines/eventos-banners-e-feedback/`
- **E2E de referência:** `e2e/specs/09_calendar_events.spec.js` 🟢

## US-08 — Auditoria Estruturada e Backup/Importação de Portal
**Como** gestor ou superadministrador,
**quero** consultar o histórico de atividades com diferenças campo a campo (antes → depois) e exportar/importar backups completos do portal,
**para** garantir rastreabilidade administrativa e portabilidade de conteúdo.
- **Units relacionadas:** `nucleo-multissite/`, `nucleo-multissite/backup-e-importacao/`
- **E2E de referência:** `e2e/specs/10_activity_records_and_news_scheduling.spec.js` 🟢

## US-09 — Provisionamento Automatizado de Portais via API v1
**Como** sistema institucional externo autorizado (`App`),
**quero** criar e atualizar portais Weby via API REST JSON já com tema populado, gestores locais e papéis padrão,
**para** automatizar a abertura de novos sites sem intervenção manual.
- **Units relacionadas:** `api-rest-v1/`, `api-rest-v1/provisionamento-de-sites/` 🟢

## US-10 — Homologação Segura Conectada ao S3 de Produção
**Como** engenheiro de infraestrutura do Cercomp,
**quero** testar uploads e álbuns reais do S3 de produção em homologação usando `ASSETS_LOCAL=true` ou `STORAGE_*_ASSETS`,
**para** validar novas versões do Weby sem risco de sobrescrever assets estáticos da produção.
- **Units relacionadas:** `infra-assets-e-pipeline/`, `infra-assets-e-pipeline/isolamento-de-assets-s3/` 🟢
