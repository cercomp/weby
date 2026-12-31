module ComponentsHelper
  # returns the mini layout  divs ---  The menu that attaches an component to a block
  def make_mini_layout
    theme = @skin.base_theme
    width = theme.layout['width'] || 500

    content_for :stylesheets, stylesheet_link_tag('mini_layout')
    divs = "<div id='mini_layout' style='width: #{width}px'>"

    theme.layout['placeholders'].map do |placeholders|
      divs += "<div class='mini_level' style='height:#{placeholders['height'] || 25}px'>"
      divs += make_placeholders_divs(theme, placeholders, width)
      divs += '</div>'
    end

    divs += '</div>'
  end

  def render_component_icon(compo)
    icon = case compo
    when Component
      compo.raw_component[:icon]
    when Hash
      compo[:icon]
    end
    return '' if icon.blank?

    if icon.match(/^fa\|/)
      fa_icon(icon.gsub('fa|', ''))
    elsif icon.match(/^flag-/)
      ''#flag(icon.gsub('flag|', ''))
      image_tag("#{icon}.svg")
    else
      icon(icon)
    end
  end

  COMPONENT_PREVIEW_SVGS = {
    'menu' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="12" y="14" width="156" height="16" rx="4" fill="#2563eb" opacity=".16"/><rect x="20" y="20" width="28" height="4" rx="2" fill="#2563eb"/><rect x="56" y="20" width="24" height="4" rx="2" fill="#64748b"/><rect x="88" y="20" width="30" height="4" rx="2" fill="#64748b"/><rect x="12" y="38" width="60" height="24" rx="4" fill="#e2e8f0"/><rect x="20" y="45" width="36" height="3" rx="1.5" fill="#475569"/><rect x="20" y="52" width="44" height="3" rx="1.5" fill="#94a3b8"/></svg>',
    'image' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="18" y="10" width="144" height="56" rx="5" fill="#dbeafe"/><circle cx="48" cy="28" r="7" fill="#60a5fa"/><path d="M24 60l32-26 24 20 22-16 48 22z" fill="#2563eb" opacity=".55"/></svg>',
    'text' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="16" y="14" width="76" height="8" rx="3" fill="#334155"/><rect x="16" y="30" width="148" height="5" rx="2.5" fill="#94a3b8"/><rect x="16" y="41" width="136" height="5" rx="2.5" fill="#94a3b8"/><rect x="16" y="52" width="96" height="5" rx="2.5" fill="#cbd5e1"/></svg>',
    'search_box' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="18" y="25" width="144" height="26" rx="13" fill="#fff" stroke="#cbd5e1" stroke-width="2"/><rect x="32" y="35" width="74" height="5" rx="2.5" fill="#94a3b8"/><circle cx="144" cy="38" r="7" fill="#2563eb" opacity=".85"/></svg>',
    'front_news' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="12" y="12" width="50" height="52" rx="4" fill="#fff" stroke="#e2e8f0"/><rect x="16" y="16" width="42" height="22" rx="2" fill="#bfdbfe"/><rect x="16" y="44" width="38" height="4" rx="2" fill="#475569"/><rect x="16" y="52" width="30" height="3" rx="1.5" fill="#94a3b8"/><rect x="66" y="12" width="50" height="52" rx="4" fill="#fff" stroke="#e2e8f0"/><rect x="70" y="16" width="42" height="22" rx="2" fill="#bbf7d0"/><rect x="70" y="44" width="38" height="4" rx="2" fill="#475569"/><rect x="70" y="52" width="28" height="3" rx="1.5" fill="#94a3b8"/><rect x="120" y="12" width="48" height="52" rx="4" fill="#fff" stroke="#e2e8f0"/><rect x="124" y="16" width="40" height="22" rx="2" fill="#fde68a"/><rect x="124" y="44" width="34" height="4" rx="2" fill="#475569"/><rect x="124" y="52" width="26" height="3" rx="1.5" fill="#94a3b8"/></svg>',
    'news_as_home' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="14" y="10" width="152" height="28" rx="4" fill="#dbeafe"/><rect x="22" y="18" width="90" height="6" rx="3" fill="#1e40af"/><rect x="14" y="45" width="72" height="20" rx="4" fill="#e2e8f0"/><rect x="94" y="45" width="72" height="20" rx="4" fill="#e2e8f0"/></svg>',
    'photo_slider' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="14" y="10" width="152" height="48" rx="5" fill="#bfdbfe"/><path d="M22 52l34-24 28 20 26-18 46 22z" fill="#2563eb" opacity=".5"/><circle cx="76" cy="65" r="3" fill="#2563eb"/><circle cx="90" cy="65" r="3" fill="#94a3b8"/><circle cx="104" cy="65" r="3" fill="#94a3b8"/></svg>',
    'albums_list' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="16" y="14" width="44" height="34" rx="4" fill="#c7d2fe"/><rect x="68" y="14" width="44" height="34" rx="4" fill="#bae6fd"/><rect x="120" y="14" width="44" height="34" rx="4" fill="#a7f3d0"/><rect x="16" y="54" width="38" height="4" rx="2" fill="#64748b"/><rect x="68" y="54" width="38" height="4" rx="2" fill="#64748b"/><rect x="120" y="54" width="38" height="4" rx="2" fill="#64748b"/></svg>',
    'youtube_wrap' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="24" y="10" width="132" height="56" rx="6" fill="#0f172a" opacity=".88"/><circle cx="90" cy="38" r="14" fill="#ef4444"/><path d="M86 31l12 7-12 7z" fill="#fff"/></svg>',
    'components_group' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="12" y="10" width="156" height="56" rx="5" fill="#fff" stroke="#2563eb" stroke-dasharray="4 3"/><rect x="22" y="20" width="64" height="36" rx="4" fill="#dbeafe"/><rect x="94" y="20" width="64" height="36" rx="4" fill="#e2e8f0"/></svg>',
    'breadcrumb' => '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="16" y="34" width="30" height="7" rx="3" fill="#2563eb"/><text x="52" y="41" font-size="10" fill="#64748b">&gt;</text><rect x="64" y="34" width="40" height="7" rx="3" fill="#64748b"/><text x="110" y="41" font-size="10" fill="#64748b">&gt;</text><rect x="122" y="34" width="42" height="7" rx="3" fill="#94a3b8"/></svg>'
  }.freeze

  def render_component_preview_svg(name)
    key = name.to_s.sub(/^components_template\|/, '')
    svg = COMPONENT_PREVIEW_SVGS[key] ||
      '<svg viewBox="0 0 180 76" xmlns="http://www.w3.org/2000/svg"><rect width="180" height="76" rx="6" fill="#f8fafc"/><rect x="16" y="14" width="148" height="48" rx="5" fill="#e2e8f0"/><rect x="28" y="26" width="64" height="6" rx="3" fill="#64748b"/><rect x="28" y="40" width="120" height="5" rx="2.5" fill="#94a3b8"/><rect x="28" y="50" width="90" height="5" rx="2.5" fill="#cbd5e1"/></svg>'
    svg.html_safe
  end

  def list_component(compo, leftout = false)
    exceptions = ['show']
    exceptions << 'edit' unless component_is_available(compo.name)
    components_html = '<li '
    components_html << "id='sort_sites_component_#{compo.id }' " unless leftout
    nickname = compo.alias.present? ? compo.alias : compo.default_alias
    component_icon = render_component_icon(compo)
    component_title = "#{t("components.#{compo.name}.name")} #{"- #{nickname}" if nickname.present?}"
    visibility_badge = case compo.visibility.to_i
                       when 1
                         content_tag(:span, t('.visibility_home_short', default: 'Home'), class: 'component-visibility-badge is-home', title: t('.visibility_home_hint', default: 'Visível apenas na página inicial'))
                       when 2
                         content_tag(:span, t('.visibility_inner_short', default: 'Interna'), class: 'component-visibility-badge is-inner', title: t('.visibility_inner_hint', default: 'Visível apenas em páginas internas'))
                       else
                         ''
                       end
    if compo.is_group?
      components_html << "class='component-#{ compo.name } "
    else
      components_html << "class='component "
    end
    components_html << "#{'disabled' unless component_is_available(compo.name)} #{compo.publish ? '' : 'deactivated'}' data-place='#{compo.place_holder}' data-component-id='#{compo.id}' data-visibility='#{compo.visibility.to_i}'>
      <div class=\"component-ctrl\">
        #{ "<span class='handle'>#{image_tag('drag.png')}</span>" if check_permission(Sites::Admin::ComponentsController, 'sort') and !leftout }
        <span class='widget-name'>
          #{ toggle_field(compo, 'publish', 'toggle', controller: :components, skin_id: compo.skin_id, remote: true, class: 'toggle-component') }
          #{if check_permission(Sites::Admin::ComponentsController, 'edit')
                link_to("#{component_icon} #{component_title} #{content_tag(:span, icon(:edit), class: 'oh-c-i')}".html_safe, edit_site_admin_skin_component_path(compo.skin_id, compo.id), class: 'widget-edit')
            else
                component_title
            end}
          #{visibility_badge}
        </span>
        <div class=\"pull-right actions\" style='min-width: 46px'>
          #{link_to(fa_icon('plus'), new_site_admin_skin_component_path(compo.skin_id, placeholder: compo.id), class: 'btn btn-default btn-xs add-subitem', title: t('.new_child_component'), aria: { label: t('.new_child_component') }) if compo.is_group? && check_permission(Sites::Admin::ComponentsController, [:new]) && !leftout}
          #{render_dropdown_menu do
              [
                (link_to(fa_icon('clone', text: t('clone')), clone_site_admin_skin_component_path(compo.skin_id, compo.id), method: :post, data: {disable_with: t('.cloning')}) if test_permission(:components, :clone)),
                make_menu(compo, except: exceptions, with_text: true, controller: Sites::Admin::ComponentsController, params: {skin_id: compo.skin_id}),
                (link_to(icon(:remove, text: t('.remove_group')), site_admin_skin_component_path(compo.skin_id, compo.id, del_group: true), title: t('.remove_group_hint'), method: :delete, data: {confirm: t('.are_you_sure_group_del', alias: compo.alias)}) if compo.is_group? && check_permission(Sites::Admin::ComponentsController, 'destroy') )
              ].compact.join.html_safe
            end}
        </div>
      </div>"
    if compo.is_group?
      components_per_group = @components.select { |comp| comp.place_holder.to_i == compo.id }
      @components = @components - components_per_group
      components_html << "<div><ul class=\"order-list\" data-place=\"#{compo.id}\">"
      components_per_group.each do |comp|
        component = Weby::Components.factory(comp)
        components_html << list_component(component, leftout)
      end
      components_html << '</ul></div>'
    end
    components_html << '</li>'
    components_html.html_safe
  end

  def grouped_available_components
    components = { 'Weby' => sort_components(Weby::Components.components(:weby)) }
    if (theme_templates = @skin.base_theme&.components_templates).present?
      components['Templates Weby'] = sort_components(theme_templates).transform_keys{|k| "components_template|#{k}" }
    end

    current_site.active_extensions.each do |extension|
      extension_components = sort_components(Weby::Components.components(extension.name.to_sym))
      components[t("extensions.#{extension.name}.name")] = extension_components if extension_components.any?
    end

    components
  end

  private
  def sort_components(components_hash)
    components_hash.map{|name, obj| [name, obj.merge(title: t("components.#{name}.name").strip)] }.sort_by{|name, obj| obj[:title] }.to_h
  end

  # Generate the mini-layout view so  the user can choose the placeholder
  def make_placeholders_divs(theme, placeholders, width)
    divs = ''
    placeholders['names'].map do |name|
      divs += "<div
                  id='mini_#{name}'
                  class='hover'
                  style='width:#{ if placeholders['widths'].nil?
                                    ((width / placeholders['names'].size).to_s + 'px')
                                  else
                                    (placeholders['widths'][placeholders['names'].index(name)].to_s + '%')
                                  end };
                   height:#{placeholders['height'] || 25}px;'>
               #{t("themes.#{theme.name}.placeholders.#{name}")}  </div>"
    end
    divs
  end
end
