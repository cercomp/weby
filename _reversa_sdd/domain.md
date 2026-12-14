# Domínio e Regras de Negócio — Weby

> Gerado pelo **Detetive** (Reversa v1.3.6) em `2026-12-08` (re-extração consolidada)
> Escala de confiança: 🟢 CONFIRMADO | 🟡 INFERIDO | 🔴 LACUNA

---

## 1. Glossário Ubíquo

| Termo | Definição no Weby | Confiança |
|-------|-------------------|-----------|
| **Site (Portal)** | Instância institucional isolada (tenant) identificada por subdomínio (`portal.ufg.br`) ou domínio próprio (`meudominio.org.br`). Pode ter **Subsites** (`parent_id`). | 🟢 |
| **Agrupamento (`Grouping`)** | Categoria de classificação de portais no catálogo público global (ex.: Unidades Acadêmicas, Pró-Reitorias). Se `hidden: true`, oculta seus sites do catálogo (`Site.visible`). | 🟢 |
| **Skin** | Instância configurada de um **Tema** (`lib/weby/themes/*`) para um site específico, guardando paleta de cores (`variables`), **Componentes** e **Estilos** CSS. Um site possui no máximo uma skin ativa por vez. | 🟢 |
| **Componente (`Component`)** | Bloco funcional posicionado em um `place_holder` do layout da Skin (ex.: menu, notícias de capa, busca, lista de álbuns, grupo de componentes). | 🟢 |
| **Estilo (`Style`)** | Folha CSS customizada vinculada a uma Skin. Pode ser própria ou **seguida** (`style_id`) de outro site que utilize o mesmo tema. | 🟢 |
| **Extensão (`Extension`)** | Módulo funcional opt-in ativado por site na tabela `extensions` (ex.: `journal`, `calendar`, `sticker`, `feedback`, `gallery`). Controla visibilidade de rotas e componentes. | 🟢 |
| **Repositório (`Repository`)** | Biblioteca de arquivos e imagens de um site (upload Paperclip com 5 variantes e lixeira). | 🟢 |
| **Conteúdo I18n (`weby_content_i18n`)** | Padrão de internacionalização do Weby que armazena traduções de título/resumo/texto em tabelas `*_i18ns` por `locale_id`. | 🟢 |
| **Notícia de Capa (`front`)** | Flag em `journal_news_sites` que promove uma notícia para o componente `front_news` respeitando ordenação (`position`) e janela `date_begin_at..date_end_at`. | 🟢 |
| **Compartilhamento Multi-Site** | Mecanismo presente em Notícias (`journal_news_sites`), Eventos (`calendar_event_sites`) e Banners (`sticker_banner_sites`) que permite exibir conteúdo de um site em outros portais da rede. | 🟢 |
| **Papel (`Role`) / Admin Local** | Conjunto de permissões por controller/ação (`rights.yml`). Um papel com `permissions == 'Admin'` em um `site_id` confere administração completa daquele portal. | 🟢 |
| **App (`apps`)** | Aplicação externa autorizada via `code` + `api_token` a consumir a API REST v1 (ex.: provisionamento automatizado de portais). | 🟢 |

---

## 2. Regras de Negócio Extraídas

### 2.1 Multi-Tenancy e Visibilidade
- **RN-01** 🟢 Todo site precisa possuir pelo menos um idioma (`Locale`) vinculado (`app/models/site.rb:59,200-204`).
- **RN-02** 🟢 Nomes de site (`name`) são únicos dentro do mesmo `parent_id` e aceitam apenas `[a-z0-9_-]` (`app/models/site.rb:55`).
- **RN-03** 🟢 A resolução de tenant distingue `localhost`/`*.localhost` de domínios externos (`app/controllers/application_controller.rb:270-273`) e mantém estado estritamente isolado por requisição/thread (`request.env['weby.site_domain']`, `Weby::Current`, `Weby::Cache.request` e `Weby::ImportContext`), sem variáveis globais mutáveis em classe (`@site_domain`, `@ritems`, `CONVAR`).
- **RN-04** 🟢 Portais inativos (`status != 'active'`) não são resolvidos pelo roteador público (`Site.active`).
- **RN-05** 🟢 Quando `maintenance_mode == 'true'`, todo acesso ao painel administrativo é bloqueado com tela de manutenção, exceto para superadministradores (`is_admin == true`) (`app/controllers/application_controller.rb:513-517`).
- **RN-06** 🟢 Ao destruir um site, todos os estilos CSS dele que estavam sendo seguidos por outros sites são automaticamente copiados para os seguidores para evitar quebra visual nos demais portais (`app/models/site.rb:44-47,194-198`).

### 2.2 Autenticação, Contas e Segurança
- **RN-07** 🟢 Login aceita `login` ou `email` (case-insensitive). Quando LDAP está configurado, autentica primeiro no LDAP (bind de serviço + busca SHA1 Base64); em caso de falha, faz fallback para senha local no banco (`app/controllers/sessions_controller.rb:39-85`).
- **RN-08** 🟢 Se `ldap.force_ldap_login == 'true'`, toda autenticação bem-sucedida via LDAP sobrescreve a senha local do usuário com valor aleatório (`clear_password!`), forçando uso exclusivo da credencial institucional (`app/controllers/sessions_controller.rb:120-122,154-156`).
- **RN-09** 🟢 O vínculo inicial de conta LDAP exige correspondência exata entre o e-mail da conta Weby existente e o melhor e-mail retornado pelo LDAP usando `ldap_email.match?` com domínio escapado (`Regexp.escape`, `app/controllers/sessions_controller.rb:99-101`); provisionamento de contas LDAP/Shibboleth gera senhas internas aleatórias seguras (`"A#{SecureRandom.hex(32)}"`).
- **RN-10** 🟢 Usuários migrados do sistema antigo (Authlogic) têm suas senhas validadas por SHA512×20 e re-criptografadas transparentemente em BCrypt no primeiro login (`app/models/user.rb:161-170`).
- **RN-11** 🟢 Usuários que sejam autores de páginas, arquivos, notícias, banners ou eventos não podem ser excluídos (`dependent: :restrict_with_error`), preservando autoria e integridade histórica (`app/models/user.rb:12-17`).
- **RN-12** 🟢 Quando `site.restrict_theme == true`, administradores locais perdem acesso ao módulo `skins`; apenas superadmins globais podem trocar ou editar temas daquele site (`app/controllers/application_controller.rb:51,403-405`).

### 2.3 Gestão Editorial (Páginas, Notícias, Eventos, Banners, Menus)
- **RN-13** 🟢 Páginas só podem anexar arquivos (`related_files`) pertencentes ao próprio site (`should_be_own_files`), impedindo vazamento cross-tenant de mídia (`app/models/page.rb:142-152`).
- **RN-14** 🟢 Notícias só aparecem publicamente quando `status == 'published'` **E** (`date_begin_at IS NULL` ou `date_begin_at <= Time.current`). Notícias com `status == 'published'` e `date_begin_at > Time.current` são classificadas como agendadas (`scheduled`) e ocultadas do scope `:published` (`vendor/engines/journal/app/models/journal/news.rb:29-32`, commit `19758b6a9`).
- **RN-15** 🟢 Notícias de capa (`available_fronts`) deixam de figurar na capa automaticamente após `date_end_at` (`vendor/engines/journal/app/models/journal/news.rb:35`).
- **RN-16** 🟢 Itens de menu propagam alterações de publicação (`publish`) e troca de menu (`menu_id`) em cascata para todos os subitens (`app/models/menu_item.rb:96-107`).
- **RN-17** 🟢 Arquivos no `Repository` possuem unicidade de nome por site incluindo itens na lixeira (`Repository.unscoped`), informando mensagem distinta quando o arquivo conflitante está na lixeira (`app/models/repository.rb:126-136`).
- **RN-18** 🟢 Alterações administrativas geram trilha de auditoria (`ActivityRecord`) contendo diff estruturado (valor anterior → novo valor) em JSONB para o model principal, traduções `i18ns` e tabelas de junção, omitindo credenciais/tokens (`app/models/activity_record.rb:68-153`).

### 2.4 Galeria de Álbuns e Visualizações
- **RN-19** 🟢 Todo álbum exige foto de capa (`cover_photo`), slug alfanumérico contendo ao menos uma letra (`SLUG_PATTERN`) e respeita o limite `photos_limit` configurado na extensão `gallery` do site (`app/models/album.rb:6,20-22,81-89`).
- **RN-20** 🟢 Fotos duplicadas pelo mesmo `image_file_name` no mesmo álbum são bloqueadas no upload; quando `limit_photo_size == 1` na extensão `gallery`, o teto cai para 1 MB por foto (`app/models/album_photo.rb:58,108-134`).
- **RN-21** 🟢 Álbuns não publicados só são visíveis para o próprio autor (e superadmins no `AlbumPhotosController`) (`app/controllers/sites/albums_controller.rb:197-199`, `album_photos_controller.rb:78`).
- **RN-22** 🟢 Endpoints de geração/download de ZIP e registro de visualização de foto bloqueiam bots/crawlers e user-agents vazios com `403 Forbidden` (`albums_controller.rb:79,99,107,201-206`, `album_photos_controller.rb:37-39`).
- **RN-23** 🟢 A visualização de fotos no Lightbox incrementa contadores em Redis (`weby:views:album_photos`) e retorna o total em tempo real (`BD + pendente Redis`), sincronizando em lote com PostgreSQL a cada 5 minutos via Sidekiq (`lib/weby/views_sync_service.rb`).
- **RN-25** 🟢 O ciclo de vida dos caches ZIP de álbuns é administrado integralmente pela aplicação: novos caches S3 são gravados sob `cache/albums/<site_id>/<album_id>/album_<version>.zip` (`CACHE_PREFIX_ROOT`), versões obsoletas são removidas após `persist_zip` e por `CleanupAlbumZipCacheJob` (callbacks `after_commit` em `Album` e `AlbumPhoto`), e caches com idade superior a `ALBUM_ZIP_CACHE_TTL_DAYS` (padrão 1 dia) são invalidados em `cached_ready?` e removidos periodicamente por `PurgeExpiredAlbumZipCachesJob` (com trava Redis `weby:album_zip:expired_sweep_scheduled` e purga retrocompatível do prefixo legado `up/<site_id>/albums/<album_id>/cache/`).

### 2.5 Infraestrutura, Busca e Storage Multi-Ambiente
- **RN-24** 🟢 Ambientes de homologação podem apontar para o S3 de produção (`STORAGE_BUCKET` / `STORAGE_BUCKET_ALBUM`) sem sobrescrever assets estáticos de produção habilitando `ASSETS_LOCAL=true` ou configurando `STORAGE_*_ASSETS` separado (`config/environments/production.rb:28,91-113`, `lib/weby/assets.rb:3-22`).
- **RN-26** 🟢 A busca dual em `Page.get_pages`, `Journal::News.get_news` e `Calendar::Event.get_events` envia opções ao Searchkick exclusivamente como keyword arguments Ruby 3.3 (`**kwargs`), normaliza paginação (`page >= 1`, `per_page >= 1`, padrão 25) e degrada automaticamente para consulta SQL (`with_db_fallback`) com `Rails.logger.warn` em caso de falha ou indisponibilidade do Elasticsearch (`lib/weby/elastic_query_helper.rb`).

---

## 3. Regras Inferidas e Lacunas Abertas

- 🟡 **Inferido (API v1):** O provisionamento de sites via `/api/v1/sites` aparenta servir a um portal/sistema administrativo externo da UFG (ex.: fluxo de solicitação de sites), dado que exige `managers` (IDs de usuários) + `theme` e popula skin/papéis automaticamente.
- 🟡 **Inferido (Tabelas ActiveStorage):** `active_storage_blobs` e `active_storage_attachments` constam no schema por preparação de migração Rails, mas nenhum model ativo utiliza `has_one_attached`/`has_many_attached` — toda mídia segue em Paperclip.
- 🔴 **LACUNA-01:** Status oficial da engine `acadufg` (`init.rb` comentado). Registrado em `_reversa_sdd/questions.md`.
- 🔴 **LACUNA-02:** Futuro da tabela `views` e módulo de estatísticas granulares (`Stats are off for now`). Registrado em `_reversa_sdd/questions.md`.
- 🔴 **LACUNA-03:** Consumidores atuais da API v1 e obrigatoriedade de checar `App.active`. Registrado em `_reversa_sdd/questions.md`.
- 🟢 **LACUNA-04 (Resolvida em 2026-12-05 / 2026-12-07):** Política de retenção e limpeza de caches ZIP de álbuns assumida pela aplicação (features `002` e `003`, TTL 1 dia + limpeza por edição/exclusão).
- 🟡 **LACUNA-05 (Parcialmente resolvida em 2026-12-05):** Eliminação de `eval()` em `Role`/`Skin`/`Component` concluída via `Weby::SafeHashSerializer`; resta apenas confirmar existência de contas Authlogic legadas em produção (`questions.md#pergunta-5`).
