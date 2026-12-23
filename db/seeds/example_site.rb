# frozen_string_literal: true

# Seed idempotente de um site completo de demonstração ("demo")
# explorando o tema Horizonte e as principais funcionalidades do Weby CMS.
# Todos os dados abaixo são 100% sintéticos.

puts '[seed] Carregando site completo de demonstração (demo / tema Horizonte)...'

pt_br = Locale.find_by!(name: 'pt-BR')
en    = Locale.find_by(name: 'en')
admin = User.find_by!(login: 'admin')

# 1. Usuários sintéticos de apoio (Editor e Autor)
def find_or_create_demo_user!(login:, email:, first_name:, last_name:, password:)
  user = User.find_or_initialize_by(login: login)
  if user.new_record?
    user.assign_attributes(
      email: email,
      first_name: first_name,
      last_name: last_name,
      password: password,
      password_confirmation: password,
      is_admin: false
    )
    user.skip_confirmation!
    user.save!
  end
  user
end

editor = find_or_create_demo_user!(
  login: 'editor_demo',
  email: 'editor.demo@exemplo.local',
  first_name: 'Ana',
  last_name: 'Editora',
  password: 'DemoUser1!'
)

author = find_or_create_demo_user!(
  login: 'autor_demo',
  email: 'autor.demo@exemplo.local',
  first_name: 'Lucas',
  last_name: 'Autor',
  password: 'DemoUser1!'
)

# 2. Site de demonstração
site = Site.find_or_initialize_by(name: 'demo')
if site.new_record?
  site.title = 'Portal Horizonte'
  site.description = 'Portal de demonstração do Weby CMS explorando todas as funcionalidades.'
  site.per_page = '10, 20, 50'
  site.status = 'active'
  site.body_width = 1200 if site.respond_to?(:body_width=)
  site.locales = [pt_br, en].compact
  site.save!
else
  missing_locales = [pt_br, en].compact.reject { |loc| site.locales.include?(loc) }
  site.locales << missing_locales if missing_locales.any?
end

# 3. Skin com tema Horizonte (paleta ocean) + população automática de extensões e componentes
skin = site.skins.find_or_initialize_by(theme: 'horizonte')
if skin.new_record?
  skin.name = 'Horizonte'
  skin.active = true
  skin.save!
elsif !skin.active?
  site.skins.update_all(active: false)
  skin.update!(active: true)
end

skin.set_variable('color_scheme', 'ocean') if skin.respond_to?(:set_variable)
skin.save!

if (theme_obj = Weby::Themes.theme('horizonte'))
  theme_obj.populate(skin, user: admin)
end

# Garante que todas as extensões principais existam para o site demo
%w[journal calendar feedback sticker].each do |ext_name|
  site.extensions.find_or_create_by!(name: ext_name)
end

# 4. Papéis locais (associa editor e autor ao site demo)
if Role.column_names.include?('site_id')
  local_admin = site.roles.find_by(name: 'Admin') || site.roles.first
  if local_admin
    local_admin.users << editor unless local_admin.users.include?(editor)
    local_admin.users << author unless local_admin.users.include?(author)
  end
end

# 5. Páginas institucionais (com suporte i18n pt-BR e en)
def find_or_create_page!(site:, user:, pt_br:, en:, pt_title:, pt_text:, en_title: nil, en_text: nil)
  existing = site.pages.joins(:i18ns).where(page_i18ns: { locale_id: pt_br.id, title: pt_title }).first
  if existing
    if en && en_title.present? && en_text.present? && !existing.i18ns.exists?(locale_id: en.id)
      existing.i18ns.create!(locale_id: en.id, title: en_title, text: en_text)
    end
    return existing
  end

  i18ns = [{ locale_id: pt_br.id, title: pt_title, text: pt_text }]
  if en && en_title.present? && en_text.present?
    i18ns << { locale_id: en.id, title: en_title, text: en_text }
  end

  site.pages.create!(
    user: user,
    publish: true,
    i18ns_attributes: i18ns
  )
end

page_sobre = find_or_create_page!(
  site: site, user: editor, pt_br: pt_br, en: en,
  pt_title: 'Sobre o Portal Horizonte',
  pt_text: '<p>O <strong>Portal Horizonte</strong> é um site de demonstração criado automaticamente pela seed do Weby CMS.</p>' \
           '<p>Ele reúne em uma única instância notícias editoriais, calendário de eventos, páginas institucionais, ' \
           'formulários de feedback, banners promocionais e encurtador nativo de URLs.</p>' \
           '<ul><li>Arquitetura multisite e multidomínio</li><li>Tema Horizonte responsivo com 6 paletas dinâmicas</li>' \
           '<li>Internacionalização (pt-BR e en)</li><li>Central de Ajuda integrada em <code>/help</code></li></ul>',
  en_title: 'About Horizonte Portal',
  en_text: '<p><strong>Horizonte Portal</strong> is a demo website automatically created by the Weby CMS seed.</p>' \
           '<p>It showcases news publishing, event calendar, institutional pages, feedback groups, banners, and native short URLs.</p>'
)

page_servicos = find_or_create_page!(
  site: site, user: editor, pt_br: pt_br, en: en,
  pt_title: 'Serviços e Recursos',
  pt_text: '<h3>O que você pode gerenciar no Weby</h3>' \
           '<ul><li><strong>Páginas dinâmicas:</strong> conteúdo estruturado com múltiplos idiomas e rascunhos.</li>' \
           '<li><strong>Notícias (Journal):</strong> publicação editorial com destaque na home, tags e RSS.</li>' \
           '<li><strong>Eventos (Calendar):</strong> agenda com filtro por intervalo de datas e exportação para Google Calendar.</li>' \
           '<li><strong>Banners (Sticker):</strong> destaques visuais com período de veiculação.</li>' \
           '<li><strong>Feedback:</strong> canais organizados por grupos de atendimento.</li>' \
           '<li><strong>Encurtador nativo:</strong> links curtos gerenciáveis em <code>/admin/short_urls</code>.</li></ul>',
  en_title: 'Services and Features',
  en_text: '<p>Discover dynamic pages, editorial news, event calendar, banners, feedback channels, and native URL shortening.</p>'
)

page_faq = find_or_create_page!(
  site: site, user: author, pt_br: pt_br, en: en,
  pt_title: 'Perguntas Frequentes',
  pt_text: '<h3>Como alterar a paleta de cores do tema Horizonte?</h3>' \
           '<p>Acesse o painel administrativo do site, abra <strong>Aparência / Temas</strong> e escolha entre as paletas ' \
           '<em>Ocean</em>, <em>Indigo</em>, <em>Emerald</em>, <em>Slate</em>, <em>Amber</em> ou <em>Crimson</em>.</p>' \
           '<h3>Onde consultar o guia de uso?</h3>' \
           '<p>A Central de Ajuda está disponível diretamente na rota <a href="/help">/help</a> (ou <code>/ajuda</code>).</p>' \
           '<h3>Como criar links curtos?</h3>' \
           '<p>Utilize o painel <code>/admin/short_urls</code> para criar e acompanhar redirecionamentos em <code>/r/:codigo</code>.</p>',
  en_title: 'Frequently Asked Questions',
  en_text: '<p>Learn how to switch color palettes in the Horizonte theme, access the built-in Help Center at /help, and manage short URLs.</p>'
)

page_acessibilidade = find_or_create_page!(
  site: site, user: editor, pt_br: pt_br, en: en,
  pt_title: 'Acessibilidade',
  pt_text: '<p>O tema <strong>Horizonte</strong> inclui boas práticas de acessibilidade desde a base:</p>' \
           '<ul><li>Link de salto direto para o conteúdo principal (<em>skip link</em>).</li>' \
           '<li>Contraste adequado e estados de foco visíveis (<code>:focus-visible</code>).</li>' \
           '<li>Respeito à preferência do sistema para movimento reduzido (<code>prefers-reduced-motion</code>).</li>' \
           '<li>Estrutura HTML5 semântica com regiões <code>banner</code>, <code>main</code>, <code>complementary</code> e <code>contentinfo</code>.</li></ul>',
  en_title: 'Accessibility',
  en_text: '<p>The <strong>Horizonte</strong> theme includes accessibility best practices out of the box:</p>' \
           '<ul><li>Skip link straight to the main content.</li>' \
           '<li>Strong contrast and visible focus states (<code>:focus-visible</code>).</li>' \
           '<li>Support for reduced motion preference (<code>prefers-reduced-motion</code>).</li>' \
           '<li>Semantic HTML5 landmarks (<code>banner</code>, <code>main</code>, <code>complementary</code>, and <code>contentinfo</code>).</li></ul>'
)

# Traduz também a página "Sobre o Portal" criada automaticamente pelo tema
if en && (sobre_home_page = site.pages.joins(:i18ns).where(page_i18ns: { locale_id: pt_br.id, title: 'Sobre o Portal' }).first)
  unless sobre_home_page.i18ns.exists?(locale_id: en.id)
    sobre_home_page.i18ns.create!(
      locale_id: en.id,
      title: 'About the Portal',
      text: '<section id="sobre-portal" class="hz-about-section">' \
            '<p>This portal uses the <strong>Horizonte</strong> theme, crafted for comfortable reading, intuitive navigation, and automatic adaptation across devices and visual identities.</p>' \
            '<div class="hz-feature-grid">' \
            '<div class="hz-feature-card"><h3>Dynamic Design</h3><p>Switch color palettes directly in the appearance panel without editing CSS.</p></div>' \
            '<div class="hz-feature-card"><h3>Mobile Ready</h3><p>Fluid layout, accessible menu, and clear typography on every screen size.</p></div>' \
            '<div class="hz-feature-card"><h3>Modular</h3><p>Built-in integration with news, calendar, feedback, banners, and help center.</p></div>' \
            '</div></section>'
    )
  end
end

# 6. Menus hierárquicos (Principal e Rodapé)
main_menu = site.menus.find_or_create_by!(name: 'Principal')

# Garante que "Sobre" esteja vinculado diretamente à página Sobre o Portal Horizonte
sobre_item = main_menu.menu_items.joins(:i18ns).where(menu_item_i18ns: { title: 'Sobre' }).first
if sobre_item && (sobre_item.target != page_sobre || sobre_item.url.present?)
  sobre_item.update!(target: page_sobre, url: nil)
end

# Garante que "Eventos" aponte para /events (e não /calendar)
eventos_item = main_menu.menu_items.joins(:i18ns).where(menu_item_i18ns: { title: 'Eventos' }).first
if eventos_item && eventos_item.url != '/events'
  eventos_item.update!(url: '/events')
end

if main_menu.root_menu_items.count < 5
  institucional = main_menu.menu_items.create!(
    i18ns_attributes: [{ locale_id: pt_br.id, title: 'Institucional' }],
    url: '#',
    position: 2
  )
  main_menu.menu_items.create!(
    parent_id: institucional.id,
    target: page_sobre,
    i18ns_attributes: [{ locale_id: pt_br.id, title: 'Sobre o Portal' }],
    position: 1
  )
  main_menu.menu_items.create!(
    parent_id: institucional.id,
    target: page_servicos,
    i18ns_attributes: [{ locale_id: pt_br.id, title: 'Serviços e Recursos' }],
    position: 2
  )
  main_menu.menu_items.create!(
    parent_id: institucional.id,
    target: page_acessibilidade,
    i18ns_attributes: [{ locale_id: pt_br.id, title: 'Acessibilidade' }],
    position: 3
  )
  main_menu.menu_items.create!(
    target: page_faq,
    i18ns_attributes: [{ locale_id: pt_br.id, title: 'FAQ' }],
    position: 6
  )
end

# Remove barra do governo (gov_bar) se existir no tema Horizonte
skin.components.where(name: 'gov_bar').destroy_all

# Garante barra de acessibilidade e idiomas no topo (first_place)
unless skin.components.exists?(name: 'menu_accessibility')
  utility_group = skin.components.find_or_create_by!(place_holder: 'first_place', name: 'components_group', alias: 'Barra de Acessibilidade e Idiomas') do |c|
    c.position = 1
    c.publish = true
    c.settings = '{:html_class=>"hz-utility-bar"}'
  end
  skin.components.find_or_create_by!(place_holder: utility_group.id.to_s, name: 'menu_accessibility') do |c|
    c.position = 1
    c.publish = true
    c.alias = 'Acessibilidade'
    c.settings = '{:font_size=>"1", :contrast=>"1", :extended_accessibility=>"0", :template=>"bar", :label_contrast=>{"pt-BR"=>"Alto contraste"}, :label_font_size=>{"pt-BR"=>"Fonte"}}'
  end
  skin.components.find_or_create_by!(place_holder: utility_group.id.to_s, name: 'menu_i18n') do |c|
    c.position = 2
    c.publish = true
    c.alias = 'Idiomas'
    c.settings = '{:dropdown=>"0", :template=>"code", :use_translator=>"0"}'
  end
end

# Garante componente de Breadcrumb nas páginas internas
unless skin.components.exists?(name: 'breadcrumb', place_holder: 'breadcrumb')
  skin.components.create!(
    place_holder: 'breadcrumb',
    name: 'breadcrumb',
    position: 1,
    publish: true,
    alias: 'Breadcrumb',
    settings: '{"label":{"pt-BR":"Você está em:","en":"You are here:"},"home_label":{"pt-BR":"Início","en":"Home"}}'
  )
end

# Garante lista de banners (sticker / banner_list) na página inicial
unless skin.components.exists?(name: 'banner_list', place_holder: 'home')
  skin.components.create!(
    place_holder: 'home',
    name: 'banner_list',
    position: 2,
    publish: true,
    alias: 'Banners em Destaque',
    settings: '{:category=>"destaque", :orientation=>"horizontal", :timer=>"5", :show_title=>"1", :show_description=>"1", :show_controls=>"0", :html_class=>"hz-banner-list"}'
  )
end

# Ordena os componentes da home colocando "Sobre o Portal" (news_as_home) em primeiro
{
  'news_as_home' => 1,
  'banner_list'  => 2,
  'front_news'   => 3,
  'event_list'   => 4
}.each do |comp_name, pos|
  skin.components.where(place_holder: 'home', name: comp_name).update_all(position: pos)
end

# Move o componente de Feed RSS/Atom para o rodapé (bottom)
if (feed_comp = skin.components.find_by(name: 'feed'))
  feed_comp.update!(place_holder: 'bottom', position: 2)
else
  skin.components.create!(
    place_holder: 'bottom',
    name: 'feed',
    position: 2,
    publish: true,
    alias: 'Feed RSS / Atom',
    settings: '{"rss_icon":"rss001.png","atom_icon":"atom001.png","align":"center"}'
  )
end
skin.components.where(place_holder: 'bottom', alias: 'Copyright').update_all(position: 3)
skin.components.where(place_holder: 'bottom', alias: 'Voltar ao Topo').update_all(position: 4)

# Garante componente Fale Conosco (feedback) na barra lateral (aside)
unless skin.components.exists?(name: 'feedback', place_holder: 'aside')
  skin.components.create!(
    place_holder: 'aside',
    name: 'feedback',
    position: 2,
    publish: true,
    alias: 'Fale Conosco',
    settings: '{"label":{"pt-BR":"Fale Conosco","en":"Contact Us"},"groups_id":"","html_class":"hz-feedback-btn"}'
  )
end
skin.components.where(place_holder: 'aside', alias: 'Acesso Rápido').update_all(position: 3)

# Corrige links /calendar -> /events, width do search_box e ícones do feed em componentes existentes
skin.components.each do |comp|
  next if comp.settings.blank?
  data = Weby::SafeHashSerializer.parse(comp.settings) rescue {}
  changed = false

  if comp.name == 'search_box' && data['width'].to_s == '100'
    data['width'] = ''
    changed = true
  elsif comp.name == 'feed' && (data['rss_icon'].to_s == '1' || data['atom_icon'].to_s == '1')
    data['rss_icon'] = 'rss001.png'
    data['atom_icon'] = 'atom001.png'
    changed = true
  end

  if changed
    comp.update_column(:settings, data.to_json)
  elsif comp.settings.include?('/calendar')
    comp.update_column(:settings, comp.settings.gsub('/calendar', '/events'))
  end
end

footer_menu = site.menus.find_or_create_by!(name: 'Rodapé')
if footer_menu.root_menu_items.empty?
  [
    ['Sobre', page_sobre, 1],
    ['Serviços', page_servicos, 2],
    ['Perguntas Frequentes', page_faq, 3],
    ['Acessibilidade', page_acessibilidade, 4]
  ].each do |title, target_page, pos|
    footer_menu.menu_items.create!(
      target: target_page,
      i18ns_attributes: [{ locale_id: pt_br.id, title: title }],
      position: pos
    )
  end
end

# 7. Notícias (Journal)
def find_or_create_news!(site:, user:, pt_br:, en:, title:, summary:, text:, status: 'published', front: true, days_ago: 0, en_title: nil, en_summary: nil, en_text: nil)
  existing = site.own_news.joins(:i18ns).where(journal_news_i18ns: { locale_id: pt_br.id, title: title }).first
  if existing
    if en && en_title.present? && !existing.i18ns.exists?(locale_id: en.id)
      existing.i18ns.create!(locale_id: en.id, title: en_title, summary: en_summary || summary, text: en_text || text)
    end
    return existing
  end

  i18ns = [{ locale_id: pt_br.id, title: title, summary: summary, text: text }]
  if en && en_title.present?
    i18ns << { locale_id: en.id, title: en_title, summary: en_summary || summary, text: en_text || text }
  end

  news = site.own_news.new(
    user: user,
    status: status,
    front: front,
    date_begin_at: days_ago.days.ago,
    i18ns_attributes: i18ns
  )
  news.save!

  Journal::NewsSite.find_or_create_by!(site_id: site.id, journal_news_id: news.id) do |ns|
    ns.front = front if ns.respond_to?(:front=)
  end
  news
end

news_destaque = find_or_create_news!(
  site: site, user: editor, pt_br: pt_br, en: en,
  title: 'Lançamento do tema Horizonte para portais multisite',
  summary: 'Conheça o novo tema responsivo e dinâmico com 6 paletas de cores configuráveis sem código.',
  text: '<p>O Weby CMS agora conta com o tema <strong>Horizonte</strong>, desenvolvido com foco em performance, ' \
        'acessibilidade e facilidade de personalização. Qualquer portal pode adotá-lo e alternar entre as paletas ' \
        '<em>Ocean</em>, <em>Indigo</em>, <em>Emerald</em>, <em>Slate</em>, <em>Amber</em> e <em>Crimson</em>.</p>',
  front: true,
  days_ago: 1,
  en_title: 'Introducing the Horizonte theme for multisite portals',
  en_summary: 'Explore the new responsive and dynamic theme with 6 customizable color palettes.',
  en_text: '<p>Weby CMS now ships with the <strong>Horizonte</strong> theme, designed for performance, accessibility, and easy customization.</p>'
)

news_destaque = find_or_create_news!(
  site: site, user: author, pt_br: pt_br, en: en,
  title: 'Central de Ajuda integrada já está disponível em /help',
  summary: 'Guias organizados por tarefa facilitam o dia a dia de editores e administradores de portais.',
  text: '<p>Editores e gestores agora encontram documentação prática diretamente dentro da aplicação através da rota ' \
        '<code>/help</code> (com alias <code>/ajuda</code>). A fonte única de verdade vive em <code>config/help_center/guides.yml</code>.</p>',
  front: true,
  days_ago: 3,
  en_title: 'Built-in Help Center is now available at /help',
  en_summary: 'Task-oriented guides make day-to-day work easier for editors and portal administrators.',
  en_text: '<p>Editors and managers can now access practical documentation directly inside the application at <code>/help</code>.</p>'
)

find_or_create_news!(
  site: site, user: editor, pt_br: pt_br, en: en,
  title: 'Calendário de eventos ganha filtro por intervalo e exportação',
  summary: 'Visualize eventos de vários dias com clareza e adicione compromissos diretamente ao Google Calendar.',
  text: '<p>A engine <strong>Calendar</strong> agora destaca sobreposição de datas e oferece botão rápido para exportar ' \
        'qualquer evento para o Google Calendar.</p>',
  front: true,
  days_ago: 5,
  en_title: 'Event calendar adds date-range filtering and export',
  en_summary: 'Clearly browse multi-day events and add any entry directly to Google Calendar.',
  en_text: '<p>The <strong>Calendar</strong> engine now supports overlapping date ranges and quick Google Calendar export.</p>'
)

find_or_create_news!(
  site: site, user: author, pt_br: pt_br, en: en,
  title: 'Encurtador nativo de URLs simplifica o compartilhamento',
  summary: 'Crie links curtos em /r/:codigo e acompanhe cliques diretamente no painel administrativo.',
  text: '<p>Com o recurso nativo de <strong>Short URLs</strong>, equipes podem compartilhar links amigáveis para páginas, ' \
        'notícias, eventos e álbuns com proteção contra bots e painel em <code>/admin/short_urls</code>.</p>',
  front: true,
  days_ago: 7,
  en_title: 'Native URL shortener simplifies sharing',
  en_summary: 'Create short links at /r/:code and track clicks directly in the admin panel.',
  en_text: '<p>With native <strong>Short URLs</strong>, teams can share friendly links for pages, news, events, and albums.</p>'
)

find_or_create_news!(
  site: site, user: author, pt_br: pt_br, en: en,
  title: 'Rascunho de exemplo: planejamento do próximo trimestre',
  summary: 'Notícia em modo rascunho para demonstrar o fluxo editorial no painel.',
  text: '<p>Este conteúdo permanece em status <code>draft</code> e não é exibido publicamente até ser publicado.</p>',
  status: 'draft',
  front: false,
  days_ago: 0,
  en_title: 'Sample draft: next quarter planning',
  en_summary: 'Draft article demonstrating the editorial workflow in the admin panel.',
  en_text: '<p>This entry remains in <code>draft</code> status and is hidden from public views until published.</p>'
)

# 8. Eventos (Calendar)
def find_or_create_event!(site:, user:, pt_br:, en: nil, name:, place:, information:, begin_at:, end_at:, kind: 'regional', en_name: nil, en_place: nil, en_information: nil)
  existing = site.events.joins(:i18ns).where(calendar_event_i18ns: { locale_id: pt_br.id, name: name }).first
  if existing
    if en && en_name.present? && !existing.i18ns.exists?(locale_id: en.id)
      existing.i18ns.create!(locale_id: en.id, name: en_name, place: en_place || place, information: en_information || information)
    end
    return existing
  end

  i18ns = [{ locale_id: pt_br.id, name: name, place: place, information: information }]
  if en && en_name.present?
    i18ns << { locale_id: en.id, name: en_name, place: en_place || place, information: en_information || information }
  end

  event = site.events.create!(
    user: user,
    begin_at: begin_at,
    end_at: end_at,
    kind: kind,
    i18ns_attributes: i18ns
  )
  Calendar::EventSite.find_or_create_by!(site_id: site.id, calendar_event_id: event.id)
  event
end

event_destaque = find_or_create_event!(
  site: site, user: editor, pt_br: pt_br, en: en,
  name: 'Oficina de Publicação e Acessibilidade Web',
  place: 'Auditório Central (Online)',
  information: '<p>Encontro prático sobre criação de páginas acessíveis, boas práticas de SEO e uso do tema Horizonte.</p>',
  begin_at: 4.days.from_now.change(hour: 14, min: 0),
  end_at: 4.days.from_now.change(hour: 16, min: 30),
  kind: 'regional',
  en_name: 'Web Publishing and Accessibility Workshop',
  en_place: 'Central Auditorium (Online)',
  en_information: '<p>Hands-on session covering accessible pages, SEO best practices, and using the Horizonte theme.</p>'
)

find_or_create_event!(
  site: site, user: editor, pt_br: pt_br, en: en,
  name: 'Semana de Tecnologia e Software Livre',
  place: 'Centro de Eventos — Campus Demo',
  information: '<p>Três dias de palestras, mesas-redondas e demonstrações práticas de portais open source.</p>',
  begin_at: 12.days.from_now.change(hour: 9, min: 0),
  end_at: 14.days.from_now.change(hour: 18, min: 0),
  kind: 'national',
  en_name: 'Technology and Free Software Week',
  en_place: 'Events Center — Demo Campus',
  en_information: '<p>Three days of talks, panels, and practical demonstrations of open source portals.</p>'
)

find_or_create_event!(
  site: site, user: author, pt_br: pt_br, en: en,
  name: 'Encontro Mensal de Editores Weby',
  place: 'Sala de Videoconferência',
  information: '<p>Alinhamento mensal sobre novidades da plataforma, calendário editorial e melhorias da Central de Ajuda.</p>',
  begin_at: 21.days.from_now.change(hour: 10, min: 0),
  end_at: 21.days.from_now.change(hour: 11, min: 30),
  kind: 'regional',
  en_name: 'Monthly Weby Editors Meetup',
  en_place: 'Video Conference Room',
  en_information: '<p>Monthly sync on platform updates, editorial calendar, and Help Center improvements.</p>'
)

find_or_create_event!(
  site: site, user: author, pt_br: pt_br, en: en,
  name: 'Retrospectiva da Instalação Inicial',
  place: 'Ambiente Local de Demonstração',
  information: '<p>Evento passado de exemplo para testar filtros por período no calendário.</p>',
  begin_at: 10.days.ago.change(hour: 15, min: 0),
  end_at: 10.days.ago.change(hour: 16, min: 0),
  kind: 'regional',
  en_name: 'Initial Setup Retrospective',
  en_place: 'Local Demo Environment',
  en_information: '<p>Sample past event for testing date-range filters in the calendar.</p>'
)

# 9. Banners (Sticker) — categorizados como "destaque" para o componente banner_list
def find_or_create_banner!(site:, user:, title:, text:, url:, position: 1, category: 'destaque')
  banner = site.own_banners.find_by(title: title)
  unless banner
    banner = site.own_banners.create!(
      user: user,
      title: title,
      text: text,
      url: url,
      publish: true,
      shareable: false,
      date_begin_at: 1.day.ago,
      date_end_at: 90.days.from_now
    )
  end
  bs = Sticker::BannerSite.find_or_create_by!(site_id: site.id, sticker_banner_id: banner.id)
  bs.position = position if bs.respond_to?(:position=)
  bs.category_list = category unless bs.category_list.map(&:downcase).include?(category.downcase)
  bs.save!
  banner
end

find_or_create_banner!(
  site: site, user: editor,
  title: 'Conheça o Tema Horizonte',
  text: 'Moderno, responsivo e pronto para ser reutilizado em outros portais do Weby.',
  url: '/news',
  position: 3
)

find_or_create_banner!(
  site: site, user: editor,
  title: 'Agenda de Eventos',
  text: 'Acompanhe oficinas, encontros e eventos de múltiplos dias no calendário.',
  url: '/events',
  position: 2
)

find_or_create_banner!(
  site: site, user: editor,
  title: 'Central de Ajuda (/help)',
  text: 'Consulte guias rápidos para editores e administradores diretamente no portal.',
  url: '/help',
  position: 1
)

# 10. Grupos de Feedback
[
  ['Suporte Técnico', 'suporte@exemplo.local'],
  ['Comunicação e Imprensa', 'comunicacao@exemplo.local'],
  ['Ouvidoria', 'ouvidoria@exemplo.local']
].each_with_index do |(name, emails), idx|
  site.groups.find_or_create_by!(name: name) do |group|
    group.emails = emails
    group.position = idx + 1
  end
end

# 11. URLs encurtadas (ShortUrl)
if defined?(ShortUrl)
  [
    ['sobre', "/p/#{page_sobre.id}", 'Sobre o Portal Horizonte'],
    ['servicos', "/p/#{page_servicos.id}", 'Serviços e Recursos'],
    ['faq', "/p/#{page_faq.id}", 'Perguntas Frequentes'],
    ['noticias', "/n/#{news_destaque.id}", 'Destaque de Notícias'],
    ['agenda', "/e/#{event_destaque.id}", 'Próximo Evento']
  ].each do |code, target_url, title|
    short = site.short_urls.find_or_initialize_by(code: code)
    if short.new_record?
      short.assign_attributes(
        user: editor,
        target_url: target_url,
        title: title,
        active: true
      )
      short.save
    end
  end
end

# 12. Traduções em inglês para itens de menu (Principal e Rodapé)
if en
  menu_translations = {
    'Início' => 'Home',
    'Sobre' => 'About',
    'Notícias' => 'News',
    'Eventos' => 'Events',
    'Ajuda' => 'Help',
    'Institucional' => 'Institutional',
    'Sobre o Portal' => 'About the Portal',
    'Serviços e Recursos' => 'Services & Features',
    'Serviços' => 'Services',
    'Acessibilidade' => 'Accessibility',
    'Perguntas Frequentes' => 'FAQ',
    'FAQ' => 'FAQ'
  }

  site.menus.includes(menu_items: :i18ns).each do |menu|
    menu.menu_items.each do |item|
      next if item.i18ns.exists?(locale_id: en.id)
      pt_i18n = item.i18ns.find_by(locale_id: pt_br.id)
      next unless pt_i18n && menu_translations[pt_i18n.title]
      item.i18ns.create!(locale_id: en.id, title: menu_translations[pt_i18n.title])
    end
  end

  # Traduções em inglês nos componentes i18n da skin Horizonte
  comp_en_map = {
    'Marca do Portal' => { 'body' => '<a href="/" class="hz-brand-link"><span class="hz-brand-mark">W</span><span class="hz-brand-text"><strong>Horizonte Portal</strong><small>Weby Multisite CMS</small></span></a>' },
    'Banner Hero' => { 'body' => '<div class="hz-hero-content"><span class="hz-badge">Horizonte Theme</span><h1>A modern, fast portal built to scale</h1><p>Explore news, event calendar, dynamic pages, integrated search, native URL shortener, and media galleries in a responsive experience.</p><div class="hz-hero-actions"><a href="/news" class="hz-btn hz-btn-primary">View news</a><a href="/events" class="hz-btn hz-btn-outline">Event schedule</a></div></div>' },
    'Acesso Rápido' => { 'body' => '<h4>Quick Links</h4><ul class="hz-quick-links"><li><a href="/news">News and announcements</a></li><li><a href="/events">Event schedule</a></li><li><a href="/albums">Photo albums</a></li><li><a href="/feed">RSS Feed</a></li><li><a href="/help">Help Center</a></li></ul>' },
    'Institucional' => { 'body' => '<h4>Horizonte Portal</h4><p>Sample multisite portal built with Weby CMS. Customize texts, links, logo, and color palette from the admin panel.</p>' },
    'Navegação' => { 'body' => '<h4>Navigation</h4><ul><li><a href="/">Home</a></li><li><a href="/news">News</a></li><li><a href="/events">Events</a></li><li><a href="/help">Help Center</a></li></ul>' },
    'Contato' => { 'body' => '<h4>Contact</h4><p>contato@exemplo.local<br />Monday to Friday, 8am to 6pm<br />Synthetic demo data</p>' },
    'Copyright' => { 'body' => '<p>Weby CMS · Horizonte Theme · Free Software under GPL-2.0 license.</p>' },
    'Últimas Notícias' => { 'label' => 'Latest News', 'link_to_all' => 'View all news' },
    'Próximos Eventos' => { 'label' => 'Upcoming Events', 'link_to_all' => 'Open full calendar' },
    'Acessibilidade' => { 'label_contrast' => 'High contrast', 'label_font_size' => 'Font size' },
    'Breadcrumb' => { 'label' => 'You are here:', 'home_label' => 'Home' },
    'Fale Conosco' => { 'label' => 'Contact Us' }
  }

  skin.components.each do |comp|
    en_fields = comp_en_map[comp.alias]
    next unless en_fields && comp.settings.present?
    data = Weby::SafeHashSerializer.parse(comp.settings) rescue {}
    changed = false
    en_fields.each do |field, val|
      if data[field].is_a?(Hash) && data[field]['en'].blank?
        data[field]['en'] = val
        changed = true
      end
    end
    comp.update_column(:settings, data.to_json) if changed
  end
end

puts '[seed] Site de demonstração "demo" pronto com sucesso!'
