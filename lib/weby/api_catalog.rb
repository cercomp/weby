# frozen_string_literal: true

require 'csv'
require 'time'

module Weby
  # Catálogo centralizado das APIs REST, documentação OpenAPI, encurtador de URLs
  # e rotas internas/JSON expostas pelo Weby e suas engines.
  class APICatalog
    CATEGORIES = [
      'API REST v1',
      'Documentação',
      'Encurtador de URLs',
      'Uploads & Mídia',
      'Internas & Engines'
    ].freeze

    ENDPOINTS = [
      # --- Documentação ---
      {
        id: 'swagger-ui',
        name: 'Swagger UI',
        category: 'Documentação',
        method: 'GET',
        path: '/api-docs',
        scope: 'Global',
        auth: 'Público',
        format: 'HTML',
        controller: 'Rswag::Ui::Engine',
        description: 'Interface interativa Swagger UI para explorar os contratos da API v1.',
        linkable: true,
        status: 'Ativa'
      },
      {
        id: 'swagger-spec',
        name: 'Especificação OpenAPI v1',
        category: 'Documentação',
        method: 'GET',
        path: '/api-docs/v1/swagger.yaml',
        scope: 'Global',
        auth: 'Público',
        format: 'YAML',
        controller: 'Rswag::Api::Engine',
        description: 'Arquivo OpenAPI 3.0.1 servido em swagger/v1/swagger.yaml.',
        linkable: true,
        status: 'Ativa'
      },

      # --- API REST v1 ---
      {
        id: 'api-root',
        name: 'Versões da API',
        category: 'API REST v1',
        method: 'GET',
        path: '/api',
        scope: 'Global',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/api#root',
        description: 'Retorna as versões disponíveis da API (v1).',
        linkable: true,
        status: 'Ativa'
      },
      {
        id: 'api-v1-root',
        name: 'Índice da API v1',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1',
        scope: 'Global',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/base#root',
        description: 'Lista os endpoints principais disponíveis na API v1.',
        linkable: true,
        status: 'Ativa'
      },
      {
        id: 'api-v1-sites-index',
        name: 'Listar sites',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/sites',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/sites#index',
        description: 'Lista sites ativos com filtro por nome e skin ativa.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-sites-show',
        name: 'Detalhar site',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/sites/:id',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/sites#show',
        description: 'Retorna dados de um site incluindo usuários e administradores locais.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-sites-create',
        name: 'Criar site',
        category: 'API REST v1',
        method: 'POST',
        path: '/api/v1/sites',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/sites#create',
        description: 'Cria um novo site com tema e gestores iniciais, aplicando seed de roles.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-sites-update',
        name: 'Atualizar site',
        category: 'API REST v1',
        method: 'PATCH/PUT',
        path: '/api/v1/sites/:id',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/sites#update',
        description: 'Atualiza atributos do site e opcionalmente substitui a lista de gestores.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-sites-destroy',
        name: 'Remover site',
        category: 'API REST v1',
        method: 'DELETE',
        path: '/api/v1/sites/:id',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/sites#destroy',
        description: 'Executa remoção definitiva do site via unscoped_destroy!.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-pages-index',
        name: 'Listar páginas',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/pages',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/pages#index',
        description: 'Lista páginas publicadas de um site específico (/api/v1/:site_id/pages).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-pages-show',
        name: 'Detalhar página',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/pages/:id',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/pages#show',
        description: 'Retorna detalhes de uma página publicada do site incluindo traduções (i18ns).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-pages-create',
        name: 'Criar página',
        category: 'API REST v1',
        method: 'POST',
        path: '/api/v1/:site_id/pages',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/pages#create',
        description: 'Cria uma página no site vinculada a um usuário autor e conteúdo multilíngue.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-pages-update',
        name: 'Atualizar página',
        category: 'API REST v1',
        method: 'PATCH/PUT',
        path: '/api/v1/:site_id/pages/:id',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/pages#update',
        description: 'Atualiza atributos, anexos e traduções de uma página existente do site.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-news-index',
        name: 'Listar notícias',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/news',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/news#index',
        description: 'Lista notícias publicadas (próprias e compartilhadas) de um site (/api/v1/:site_id/news).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-news-show',
        name: 'Detalhar notícia',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/news/:id',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/news#show',
        description: 'Retorna detalhes de uma notícia publicada do site incluindo traduções (i18ns).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-news-create',
        name: 'Criar notícia',
        category: 'API REST v1',
        method: 'POST',
        path: '/api/v1/:site_id/news',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/news#create',
        description: 'Cria uma notícia no site vinculada a um usuário autor e conteúdo multilíngue.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-news-update',
        name: 'Atualizar notícia',
        category: 'API REST v1',
        method: 'PATCH/PUT',
        path: '/api/v1/:site_id/news/:id',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/news#update',
        description: 'Atualiza atributos, anexos e traduções de uma notícia existente do site.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-events-index',
        name: 'Listar eventos',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/events',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/events#index',
        description: 'Lista eventos (próprios e compartilhados) de um site (/api/v1/:site_id/events).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-events-show',
        name: 'Detalhar evento',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/events/:id',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/events#show',
        description: 'Retorna detalhes de um evento do site incluindo traduções (i18ns).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-events-create',
        name: 'Criar evento',
        category: 'API REST v1',
        method: 'POST',
        path: '/api/v1/:site_id/events',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/events#create',
        description: 'Cria um evento no site vinculado a um usuário autor e conteúdo multilíngue.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-events-update',
        name: 'Atualizar evento',
        category: 'API REST v1',
        method: 'PATCH/PUT',
        path: '/api/v1/:site_id/events/:id',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/events#update',
        description: 'Atualiza atributos, anexos e traduções de um evento existente do site.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-banners-index',
        name: 'Listar banners',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/banners',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/banners#index',
        description: 'Lista banners publicados e vigentes (próprios e compartilhados) do site (/api/v1/:site_id/banners).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-banners-show',
        name: 'Detalhar banner',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/banners/:id',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/banners#show',
        description: 'Retorna detalhes de um banner publicado pertencente ou compartilhado com o site.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-banners-create',
        name: 'Criar banner',
        category: 'API REST v1',
        method: 'POST',
        path: '/api/v1/:site_id/banners',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/banners#create',
        description: 'Cria um banner no site vinculado a um usuário autor.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-banners-update',
        name: 'Atualizar banner',
        category: 'API REST v1',
        method: 'PATCH/PUT',
        path: '/api/v1/:site_id/banners/:id',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/banners#update',
        description: 'Atualiza atributos e vigência de um banner existente do site.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-menus-index',
        name: 'Listar menus',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/menus',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/menus#index',
        description: 'Lista os menus pertencentes a um site (/api/v1/:site_id/menus).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-menu-items-index',
        name: 'Listar itens de menu',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/:site_id/menu_items/:id',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'api/v1/menu_items#index',
        description: 'Lista itens publicados de um menu do site (:id = ID do menu).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-menu-items-create',
        name: 'Criar item de menu',
        category: 'API REST v1',
        method: 'POST',
        path: '/api/v1/:site_id/menu_items',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/menu_items#create',
        description: 'Adiciona um novo item de navegação com suporte a hierarquia e i18n.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-menu-items-update',
        name: 'Atualizar item de menu',
        category: 'API REST v1',
        method: 'PATCH/PUT',
        path: '/api/v1/:site_id/menu_items/:id',
        scope: 'Subdomínio',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/menu_items#update',
        description: 'Atualiza destino, visibilidade, classe HTML e traduções de um item.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-components-index',
        name: 'Listar componentes do site',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/components',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/components#index',
        description: 'Retorna os componentes raiz da skin ativa de um site (parâmetro id).',
        status: 'Ativa'
      },
      {
        id: 'api-v1-components-update',
        name: 'Publicar/ocultar componente',
        category: 'API REST v1',
        method: 'PATCH/PUT',
        path: '/api/v1/components/:id',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/components#update',
        description: 'Atualiza o status de publicação (publish) de um componente.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-users-find',
        name: 'Buscar usuário',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/users/find',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/users#find',
        description: 'Localiza usuário por e-mail ou login institucional.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-locales-index',
        name: 'Listar idiomas',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/locales',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/locales#index',
        description: 'Lista todos os idiomas cadastrados no sistema.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-themes-index',
        name: 'Listar temas públicos',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/themes',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/themes#index',
        description: 'Retorna os temas não privados disponíveis para criação de sites.',
        status: 'Ativa'
      },
      {
        id: 'api-v1-groupings-index',
        name: 'Listar agrupamentos',
        category: 'API REST v1',
        method: 'GET',
        path: '/api/v1/groupings',
        scope: 'Global',
        auth: 'App Token',
        format: 'JSON',
        controller: 'api/v1/groupings#index',
        description: 'Lista os agrupamentos institucionais cadastrados.',
        status: 'Ativa'
      },

      # --- Encurtador de URLs ---
      {
        id: 'short-url-shorten',
        name: 'Encurtar URL pública',
        category: 'Encurtador de URLs',
        method: 'POST',
        path: '/r/shorten',
        scope: 'Subdomínio',
        auth: 'Público (CSRF + Bot Guard)',
        format: 'JSON',
        controller: 'sites/short_urls#shorten',
        description: 'Gera ou reutiliza URL curta para caminhos canônicos (/p, /n, /e, /a, /events, /news, /pages, /albums).',
        status: 'Ativa'
      },
      {
        id: 'short-url-redirect',
        name: 'Redirecionar URL curta',
        category: 'Encurtador de URLs',
        method: 'GET',
        path: '/r/:code',
        scope: 'Subdomínio',
        auth: 'Público',
        format: '302 Redirect',
        controller: 'sites/short_urls#redirect',
        description: 'Contabiliza clique (ignorando bots) e redireciona com Cache-Control: no-store.',
        status: 'Ativa'
      },
      {
        id: 'short-url-admin-quick-create',
        name: 'Criação rápida de link curto',
        category: 'Encurtador de URLs',
        method: 'POST',
        path: '/admin/short_urls/quick_create',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'sites/admin/short_urls#quick_create',
        description: 'Endpoint administrativo do site para encurtamento rápido de URLs.',
        status: 'Ativa'
      },
      {
        id: 'short-url-admin-toggle',
        name: 'Ativar/desativar link curto',
        category: 'Encurtador de URLs',
        method: 'PUT',
        path: '/admin/short_urls/:id/toggle',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'HTML/JSON',
        controller: 'sites/admin/short_urls#toggle',
        description: 'Alterna o estado ativo/inativo de uma URL encurtada do site.',
        status: 'Ativa'
      },

      # --- Uploads & Mídia ---
      {
        id: 'upload-presign',
        name: 'Gerar URL pré-assinada (S3)',
        category: 'Uploads & Mídia',
        method: 'POST',
        path: '/admin/uploads/presign',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'sites/admin/uploads#presign',
        description: 'Assina upload direto ao S3 para repositório ou álbuns de fotos.',
        status: 'Ativa'
      },
      {
        id: 'upload-complete',
        name: 'Confirmar upload direto',
        category: 'Uploads & Mídia',
        method: 'POST',
        path: '/admin/uploads/complete',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'sites/admin/uploads#complete',
        description: 'Verifica integridade, tamanho e escopo do objeto enviado ao S3.',
        status: 'Ativa'
      },
      {
        id: 'upload-multipart-init',
        name: 'Iniciar upload multipart',
        category: 'Uploads & Mídia',
        method: 'POST',
        path: '/admin/uploads/multipart_init',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'sites/admin/uploads#multipart_init',
        description: 'Inicia envio em partes (multipart) direto para o storage S3.',
        status: 'Ativa'
      },
      {
        id: 'upload-multipart-complete',
        name: 'Finalizar upload multipart',
        category: 'Uploads & Mídia',
        method: 'POST',
        path: '/admin/uploads/multipart_complete',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'sites/admin/uploads#multipart_complete',
        description: 'Conclui e valida o objeto montado a partir das partes enviadas.',
        status: 'Ativa'
      },
      {
        id: 'album-photo-download',
        name: 'Download de foto (Presigned 302)',
        category: 'Uploads & Mídia',
        method: 'GET',
        path: '/a/:album_id/album_photos/:id/download',
        scope: 'Subdomínio',
        auth: 'Público (Bot Guard)',
        format: '302 Redirect',
        controller: 'sites/album_photos#download',
        description: 'Redireciona via S3 Presigned URL sem consumir RAM no Puma. Bloqueia crawlers.',
        status: 'Ativa'
      },
      {
        id: 'album-photo-register-view',
        name: 'Registrar visualização de foto',
        category: 'Uploads & Mídia',
        method: 'POST',
        path: '/a/:album_id/album_photos/:id/register_view',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'sites/album_photos#register_view',
        description: 'Incrementa métrica de visualização de foto em galeria.',
        status: 'Ativa'
      },
      {
        id: 'album-prepare-download',
        name: 'Solicitar ZIP assíncrono do álbum',
        category: 'Uploads & Mídia',
        method: 'POST',
        path: '/a/:id/prepare_download',
        scope: 'Subdomínio',
        auth: 'Público (Bot Guard)',
        format: 'JSON',
        controller: 'sites/albums#prepare_download',
        description: 'Enfileira geração de arquivo ZIP via Sidekiq (TTL de 1 dia).',
        status: 'Ativa'
      },
      {
        id: 'album-download-status',
        name: 'Consultar status do ZIP do álbum',
        category: 'Uploads & Mídia',
        method: 'GET',
        path: '/a/:id/download_status',
        scope: 'Subdomínio',
        auth: 'Público (Bot Guard)',
        format: 'JSON',
        controller: 'sites/albums#download_status',
        description: 'Retorna andamento e link quando o ZIP assíncrono estiver pronto.',
        status: 'Ativa'
      },

      # --- Internas & Engines ---
      {
        id: 'sticker-banners-index',
        name: 'Banners do site (Sticker)',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/banners',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'sticker/banners#index',
        description: 'Rota JSON da engine Sticker para listagem de banners publicados.',
        status: 'Ativa'
      },
      {
        id: 'journal-feed-rss',
        name: 'Feed RSS de notícias (Journal)',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/feed',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'RSS',
        controller: 'journal/news#index',
        description: 'Feed RSS limitado a 20 itens, cache HTTP/Redis e sem Set-Cookie.',
        status: 'Ativa'
      },
      {
        id: 'calendar-events-feed',
        name: 'Eventos do calendário (Calendar)',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/calendar',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'HTML/JSON',
        controller: 'calendar/events#calendar',
        description: 'Consulta eventos filtrados por sobreposição de datas (máx. 93 dias / 500 eventos).',
        status: 'Ativa'
      },
      {
        id: 'count-click',
        name: 'Contador de cliques',
        category: 'Internas & Engines',
        method: 'POST',
        path: '/count/:model/:id',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'application#count_click',
        description: 'Registra cliques em itens públicos rastreados pelo portal.',
        status: 'Ativa'
      },
      {
        id: 'search-endpoint',
        name: 'Busca interna do site',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/search',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'HTML/JSON',
        controller: 'sites/searches#index',
        description: 'Busca via Elasticsearch com fallback seguro para banco de dados.',
        status: 'Ativa'
      },
      {
        id: 'check-slug-pages',
        name: 'Validar slug de páginas',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/p/check_slug',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'sites/pages#check_slug',
        description: 'Verifica disponibilidade de slug para páginas.',
        status: 'Ativa'
      },
      {
        id: 'check-slug-news',
        name: 'Validar slug de notícias',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/n/check_slug',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'journal/news#check_slug',
        description: 'Verifica disponibilidade de slug para notícias (Journal).',
        status: 'Ativa'
      },
      {
        id: 'check-slug-events',
        name: 'Validar slug de eventos',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/e/check_slug',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'calendar/events#check_slug',
        description: 'Verifica disponibilidade de slug para eventos (Calendar).',
        status: 'Ativa'
      },
      {
        id: 'check-slug-albums',
        name: 'Validar slug de álbuns',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/a/check_slug',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'JSON',
        controller: 'sites/albums#check_slug',
        description: 'Verifica disponibilidade de slug para álbuns de fotos.',
        status: 'Ativa'
      },
      {
        id: 'admin-users-search-global',
        name: 'Autocomplete de usuários (Global)',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/admin/users/search',
        scope: 'Global',
        auth: 'Admin',
        format: 'JSON',
        controller: 'admin/users#search',
        description: 'Busca rápida de usuários para atribuição de permissões globais.',
        status: 'Ativa'
      },
      {
        id: 'admin-users-search-site',
        name: 'Autocomplete de usuários (Site)',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/admin/users/search',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'sites/admin/users#search',
        description: 'Busca rápida de usuários para vinculação de papéis no site.',
        status: 'Ativa'
      },
      {
        id: 'journal-news-update-draft',
        name: 'Salvar rascunho de notícia',
        category: 'Internas & Engines',
        method: 'POST/PATCH',
        path: '/admin/news/update_draft',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'journal/admin/news#update_draft',
        description: 'Auto-save assíncrono de rascunho durante edição de notícia.',
        status: 'Ativa'
      },
      {
        id: 'journal-news-restore-draft',
        name: 'Restaurar rascunho de notícia',
        category: 'Internas & Engines',
        method: 'POST',
        path: '/admin/news/restore_draft',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'journal/admin/news#restore_draft',
        description: 'Restaura versão salva em rascunho de uma notícia.',
        status: 'Ativa'
      },
      {
        id: 'journal-news-toggle-publish',
        name: 'Publicar/despublicar notícia',
        category: 'Internas & Engines',
        method: 'PATCH/PUT',
        path: '/admin/news/:id/toggle_publish',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'journal/admin/news#toggle_publish',
        description: 'Alterna rapidamente o status de publicação de uma notícia.',
        status: 'Ativa'
      },
      {
        id: 'calendar-available-sites-share',
        name: 'Sites disponíveis para compartilhar evento',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/admin/events/:id/available_sites_for_share',
        scope: 'Subdomínio',
        auth: 'Sessão / Permissão',
        format: 'JSON',
        controller: 'calendar/admin/events#available_sites_for_share',
        description: 'Lista portais elegíveis para compartilhamento de um evento.',
        status: 'Ativa'
      },
      {
        id: 'help-context',
        name: 'Ajuda contextual',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/help/context',
        scope: 'Global',
        auth: 'Público',
        format: 'JSON',
        controller: 'help#context',
        description: 'Retorna dicas contextuais da Central de Ajuda para o controller atual.',
        status: 'Ativa'
      },
      {
        id: 'sitemap-xml',
        name: 'Sitemap XML',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/sitemap.xml',
        scope: 'Subdomínio',
        auth: 'Público',
        format: 'XML',
        controller: 'sites#sitemap',
        description: 'Mapa XML do site para indexação por mecanismos de busca.',
        status: 'Ativa'
      },
      {
        id: 'robots-txt',
        name: 'Robots.txt',
        category: 'Internas & Engines',
        method: 'GET',
        path: '/robots.txt',
        scope: 'Global',
        auth: 'Público',
        format: 'TXT',
        controller: 'sites#robots',
        description: 'Diretivas de rastreamento para crawlers.',
        linkable: true,
        status: 'Ativa'
      }
    ].freeze

    def self.all
      ENDPOINTS
    end

    def self.categories
      CATEGORIES
    end

    def self.scopes
      ENDPOINTS.map { |e| e[:scope] }.uniq.sort
    end

    def self.auth_types
      ENDPOINTS.map { |e| e[:auth] }.uniq.sort
    end

    def self.http_methods
      %w[GET POST PUT PATCH DELETE]
    end

    def self.filter(search: nil, category: nil, scope: nil, auth: nil, method: nil)
      results = ENDPOINTS

      if category && !category.to_s.strip.empty?
        results = results.select { |e| e[:category] == category }
      end

      if scope && !scope.to_s.strip.empty?
        results = results.select { |e| e[:scope] == scope }
      end

      if auth && !auth.to_s.strip.empty?
        results = results.select { |e| e[:auth] == auth }
      end

      if method && !method.to_s.strip.empty?
        m = method.to_s.upcase
        results = results.select { |e| e[:method].to_s.upcase.include?(m) }
      end

      if search && !search.to_s.strip.empty?
        term = search.to_s.strip.downcase
        results = results.select do |e|
          [e[:name], e[:path], e[:controller], e[:description], e[:category], e[:format]]
            .compact
            .any? { |field| field.to_s.downcase.include?(term) }
        end
      end

      results
    end

    def self.counts_by_category
      counts = CATEGORIES.each_with_object({}) { |cat, h| h[cat] = 0 }
      ENDPOINTS.each do |entry|
        counts[entry[:category]] = counts[entry[:category]].to_i + 1
      end
      counts
    end

    CSV_HEADERS = %i[id name category method path scope auth format controller description status].freeze

    def self.to_csv(endpoints = ENDPOINTS)
      CSV.generate(headers: true) do |csv|
        csv << CSV_HEADERS.map(&:to_s)
        Array(endpoints).each do |entry|
          csv << CSV_HEADERS.map { |key| entry[key].to_s }
        end
      end
    end

    def self.to_json_payload(endpoints = ENDPOINTS)
      list = Array(endpoints)
      {
        generated_at: Time.now.utc.iso8601,
        total: list.size,
        endpoints: list
      }
    end
  end
end
