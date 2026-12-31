module ActivityRecordsHelper
  def build_loggeable_url activity_record
    return nil unless activity_record.is_linkable?
    case activity_record.loggeable_type
    when 'Repository'
      if activity_record.loggeable
        main_app.site_admin_repository_url(activity_record.loggeable_id, subdomain: activity_record.site)
      else
        main_app.site_admin_repositories_url(subdomain: activity_record.site)
      end
    when 'Journal::News'
      if activity_record.loggeable
        admin_news_url(activity_record.loggeable_id, subdomain: activity_record.site)
      else
        admin_news_index_url(subdomain: activity_record.site)
      end
    when 'Sticker::Banner'
      if activity_record.loggeable
        admin_banner_url(activity_record.loggeable_id, subdomain: activity_record.site)
      else
        admin_banners_url(subdomain: activity_record.site)
      end
    when 'Calendar::Event'
      if activity_record.loggeable
        admin_event_url(activity_record.loggeable_id, subdomain: activity_record.site)
      else
        admin_events_url(subdomain: activity_record.site)
      end
    when 'Page'
      if activity_record.loggeable
        main_app.site_admin_page_url(activity_record.loggeable_id, subdomain: activity_record.site)
      else
        main_app.site_admin_pages_url(subdomain: activity_record.site)
      end
    when 'Site'
      main_app.site_admin_url(subdomain: activity_record.loggeable)
    when 'Component'
      if activity_record.loggeable
        main_app.site_admin_skin_url(activity_record.loggeable.skin_id, subdomain: activity_record.site)
      else
        main_app.site_admin_skins_url(subdomain: activity_record.site)
      end
    when 'Style'
      if activity_record.loggeable
        main_app.site_admin_skin_style_url(activity_record.loggeable.skin_id, activity_record.loggeable_id, subdomain: activity_record.site)
      else
        main_app.site_admin_skins_url(subdomain: activity_record.site, anchor: 'tab-styles')
      end
    when 'AlbumPhoto'
      if activity_record.loggeable
        main_app.site_admin_album_album_photo_url(activity_record.loggeable.album_id, activity_record.loggeable_id, subdomain: activity_record.site)
      else
        main_app.site_admin_albums_url(subdomain: activity_record.site)
      end
    when 'App'
      if activity_record.site
        main_app.site_admin_apis_url(subdomain: activity_record.site, tab: 'apps')
      else
        main_app.admin_apis_url(subdomain: nil, tab: 'apps')
      end
    when 'User'
      if activity_record.site
        main_app.manage_roles_site_admin_users_url(subdomain: activity_record.site)
      elsif activity_record.loggeable
        main_app.admin_user_url(activity_record.loggeable_id, subdomain: nil)
      else
        main_app.admin_users_url(subdomain: nil)
      end
    else
      loggeable_url(activity_record)
    end
  end

  def activity_action_badge(activity_record)
    note = activity_record.note.to_s
    action = activity_record.action.to_s

    icon_name = 'cog'
    badge_class = 'label-default'
    action_text = t(".#{note}", default: note.humanize)

    if note == 'uploaded_file'
      icon_name = 'upload'
      badge_class = 'label-success'
      action_text = t('.uploaded_file', default: 'Upload de Arquivo')
    elsif note =~ /created_/ || action == 'create'
      icon_name = 'plus-circle'
      badge_class = 'label-success'
      action_text = t('.created', default: 'Criação')
    elsif note =~ /updated_/ || action == 'update'
      icon_name = 'pencil'
      badge_class = 'label-info'
      action_text = t('.updated', default: 'Edição')
    elsif note =~ /destroy|recycle_bin/ || action == 'destroy'
      icon_name = 'trash'
      badge_class = 'label-danger'
      action_text = t('.deleted', default: 'Exclusão / Lixeira')
    elsif note =~ /restored_/
      icon_name = 'undo'
      badge_class = 'label-warning'
      action_text = t('.restored', default: 'Restauração')
    elsif note =~ /shared_/
      icon_name = 'share-alt'
      badge_class = 'label-primary'
      action_text = t('.shared', default: 'Compartilhamento')
    end

    content_tag(:span, class: "label #{badge_class}") do
      "#{fa_icon(icon_name)} #{action_text}".html_safe
    end
  end

  def activity_item_view(activity_record)
    title = activity_record.target_title
    is_deleted = activity_record.item_deleted?
    url = build_loggeable_url(activity_record)

    icon_class = case activity_record.loggeable_type
                 when 'Repository'
                   'fa-file-image-o'
                 when 'Journal::News'
                   'fa-newspaper-o'
                 when 'Page'
                   'fa-file-text-o'
                 when 'Component'
                   'fa-cogs'
                 when 'Menu', 'MenuItem'
                   'fa-bars'
                 when 'User'
                   'fa-user'
                 when 'Skin'
                   'fa-paint-brush'
                 else
                   'fa-cube'
                 end

    content = ''.tap do |html|
      html << "<i class=\"fa #{icon_class} text-muted\" style=\"margin-right: 4px;\"></i>"
      if url.present? && !is_deleted
        html << link_to(title, url, class: 'action-link font-weight-bold')
      else
        html << "<strong>#{h(title)}</strong>"
      end

      if is_deleted
        html << " <span class=\"text-muted small\"><em>(#{t('.deleted_item', default: 'Item excluído')})</em></span>"
      end
    end.html_safe

    content
  end

  def activity_user_view(activity_record)
    user = activity_record.user
    return content_tag(:span, t('.system', default: 'Sistema'), class: 'text-muted') unless user

    name = user.fullname.presence || "#{user.first_name} #{user.last_name}".strip
    name = user.login if name.blank?

    content_tag(:span) do
      "<i class=\"fa fa-user text-muted\"></i> #{h(name)} <small class=\"text-muted\">(#{h(user.login)})</small>".html_safe
    end
  end

  def activity_record_attr_name(activity_record, attribute)
    attr_str = attribute.to_s
    locale_match = attr_str.match(/\s*\(([^)]+)\)\z/)
    locale_suffix = locale_match ? " (#{locale_match[1]})" : ""
    base_attr = attr_str.sub(/\s*\([^)]+\)\z/, '')

    model_class = activity_record.loggeable_type.safe_constantize

    name = case base_attr
    when 'date_begin_at'
      I18n.t('activity_records.attr_date_begin_at', default: 'Data de publicação / início')
    when 'date_end_at'
      I18n.t('activity_records.attr_date_end_at', default: 'Data de término / despublicação')
    when 'repository_id', 'image'
      I18n.t('activity_records.attr_image', default: 'Imagem principal')
    when 'category_list'
      I18n.t('activity_records.attr_category_list', default: 'Categorias')
    when 'front'
      I18n.t('activity_records.attr_front', default: 'Destaque na capa')
    when 'status'
      I18n.t('activity_records.attr_status', default: 'Status de publicação')
    when 'slug'
      I18n.t('activity_records.attr_slug', default: 'Identificador da URL (slug)')
    when 'source'
      I18n.t('activity_records.attr_source', default: 'Fonte')
    when 'url'
      I18n.t('activity_records.attr_url', default: 'Link / URL')
    when 'text_type'
      I18n.t('activity_records.attr_text_type', default: 'Tipo do texto')
    when 'title'
      I18n.t('activity_records.attr_title', default: 'Título')
    when 'summary'
      I18n.t('activity_records.attr_summary', default: 'Resumo')
    when 'text'
      I18n.t('activity_records.attr_text', default: 'Conteúdo')
    when 'begin_at'
      I18n.t('activity_records.attr_begin_at', default: 'Data de início')
    when 'end_at'
      I18n.t('activity_records.attr_end_at', default: 'Data de término')
    when 'place'
      I18n.t('activity_records.attr_place', default: 'Local')
    when 'information'
      I18n.t('activity_records.attr_information', default: 'Informações')
    else
      if model_class.respond_to?(:human_attribute_name)
        model_class.human_attribute_name(base_attr)
      else
        base_attr.humanize
      end
    end

    "#{name}#{locale_suffix}"
  end

  def format_diff_display(attribute, value, other_value: nil, side: :before)
    return content_tag(:span, I18n.t('activity_records.empty_value', default: '(vazio)'), class: 'text-muted') if value.blank?

    base_attr = attribute.to_s.sub(/\s*\([^)]+\)\z/, '')

    case base_attr
    when 'status'
      badge_class = case value.to_s
                    when 'published' then 'label-success'
                    when 'review' then 'label-info'
                    when 'draft' then 'label-warning'
                    else 'label-default'
                    end
      status_label = I18n.t("journal.admin.news.form.#{value}", default: value.to_s.humanize)
      content_tag(:span, status_label, class: "label #{badge_class}")
    when 'front'
      if value == 'Sim' || value == true
        content_tag(:span, I18n.t('activity_records.yes', default: 'Sim (destaque)'), class: 'label label-success')
      else
        content_tag(:span, I18n.t('activity_records.no', default: 'Não'), class: 'label label-default')
      end
    when 'text', 'summary', 'information'
      value_str = value.to_s
      if other_value.present? && (value_str.length > 120 || other_value.to_s.length > 120)
        before_val = side == :before ? value_str : other_value.to_s
        after_val = side == :before ? other_value.to_s : value_str
        diff = Weby::DiffHighlighter.compute(before_val, after_val, context: 45, max_length: 300)

        unless diff[:identical]
          changed = side == :before ? diff[:changed_before] : diff[:changed_after]
          mark_bg = side == :before ? '#fecaca' : '#bbf7d0'
          mark_color = side == :before ? '#7f1d1d' : '#14532d'

          parts = []
          parts << '…' if diff[:truncated_before]
          parts << h(diff[:prefix_context]) if diff[:prefix_context].present?
          parts << content_tag(:mark, h(changed), style: "background-color: #{mark_bg}; color: #{mark_color}; padding: 1px 3px; border-radius: 2px; font-weight: 600;") if changed.present?
          parts << h(diff[:suffix_context]) if diff[:suffix_context].present?
          parts << '…' if diff[:truncated_after]

          return content_tag(:div, class: 'diff-text-block') do
            safe_join(parts) +
              content_tag(:small, " (trecho alterado de #{value_str.length} caracteres)", class: 'text-muted', style: 'display: block; margin-top: 4px;')
          end
        end
      end

      if value_str.length > 200
        content_tag(:div, class: 'diff-text-block') do
          content_tag(:span, truncate(value_str, length: 180)) +
          content_tag(:small, " (#{value_str.length} caracteres)", class: 'text-muted')
        end
      else
        simple_format(h(value_str))
      end
    else
      h(value.to_s)
    end
  end

  def format_activity_params(raw_params, indent: 2)
    text = raw_params.to_s.strip
    return '' if text.empty?

    spaces = [indent.to_i, 2].max
    indent_str = ' ' * spaces

    # 1. Valid JSON
    begin
      parsed = JSON.parse(text)
      return JSON.pretty_generate(parsed, indent: indent_str)
    rescue JSON::ParserError
      # continue
    end

    # 2. YAML (e.g. "---\n...")
    if text.start_with?('---')
      begin
        parsed = YAML.safe_load(text, permitted_classes: [Symbol, Time, Date, DateTime, BigDecimal], aliases: true)
        return JSON.pretty_generate(normalize_params_for_json(parsed), indent: indent_str) if parsed.is_a?(Hash) || parsed.is_a?(Array)
      rescue StandardError
        # continue
      end
    end

    # 3. Ruby Hash#inspect / ActionController::Parameters#inspect (e.g. {"a"=>"b", "c"=>{"d"=>"e"}})
    pretty_print_structured_text(text, indent_str)
  end

  private def normalize_params_for_json(obj)
    case obj
    when Hash
      obj.each_with_object({}) { |(k, v), h| h[k.to_s] = normalize_params_for_json(v) }
    when Array
      obj.map { |v| normalize_params_for_json(v) }
    when Symbol
      obj.to_s
    else
      obj
    end
  end

  private def pretty_print_structured_text(text, indent_str)
    result = +''
    level = 0
    in_string = false
    string_char = nil
    escaped = false
    i = 0
    len = text.length

    while i < len
      ch = text[i]

      if in_string
        result << ch
        if escaped
          escaped = false
        elsif ch == '\\'
          escaped = true
        elsif ch == string_char
          in_string = false
          string_char = nil
        end
        i += 1
        next
      end

      case ch
      when '"', "'"
        in_string = true
        string_char = ch
        result << ch
      when '{', '['
        next_non_ws = text[i + 1..]&.lstrip&.[](0)
        closing = ch == '{' ? '}' : ']'
        if next_non_ws == closing
          result << ch << closing
          i += 1 while i + 1 < len && text[i + 1] != closing
          i += 1
        else
          level += 1
          result << ch << "\n" << (indent_str * level)
        end
      when '}', ']'
        level = [level - 1, 0].max
        result.rstrip!
        result << "\n" << (indent_str * level) << ch
      when ','
        result << ch << "\n" << (indent_str * level)
        i += 1 while i + 1 < len && text[i + 1] == ' '
      when "\n", "\r"
        # skip raw newlines outside strings
      else
        if ch == ' ' && result.end_with?("\n", indent_str)
          # skip extra leading spaces after newline
        else
          result << ch
        end
      end

      i += 1
    end

    result
  end

  def activity_differences_summary(activity_record)
    return unless activity_record.has_differences?

    diffs = activity_record.differences
    content_tag(:div, class: 'activity-diff-summary table-meta-sub', style: 'margin-top: 5px; font-size: 12px;') do
      if diffs.size == 1
        attr_name, (before_val, after_val) = diffs.first
        label = activity_record_attr_name(activity_record, attr_name)
        before_short, after_short = Weby::DiffHighlighter.summary_pair(before_val, after_val)

        before_display = before_short.present? ? content_tag(:del, before_short, style: 'color: #b91c1c;') : content_tag(:em, I18n.t('activity_records.empty', default: 'vazio'), class: 'text-muted')
        after_display = after_short.present? ? content_tag(:strong, after_short, style: 'color: #15803d;') : content_tag(:em, I18n.t('activity_records.empty', default: 'vazio'), class: 'text-muted')

        "<i class=\"fa fa-exchange text-info\" style=\"margin-right: 3px;\"></i> <strong>#{h(label)}:</strong> de #{before_display} para #{after_display}".html_safe
      else
        labels = diffs.keys.map { |k| activity_record_attr_name(activity_record, k) }
        "<i class=\"fa fa-exchange text-info\" style=\"margin-right: 3px;\"></i> <strong>#{I18n.t('activity_records.changed_fields', default: 'Alterações')}:</strong> <span class=\"text-muted\">#{h(labels.join(', '))}</span>".html_safe
      end
    end
  end

  private

  def loggeable_url activity_record
    case activity_record.controller
    when 'menu_items'
      opts = {subdomain: activity_record.site}
      if activity_record.loggeable
        opts[:menu] = activity_record.loggeable.menu_id
      end
      main_app.site_admin_menus_url(opts)
    else
      prefix = activity_record.site ? :site_admin : :admin
      polymorphic_url([prefix, activity_record.loggeable], subdomain: activity_record.site)
    end
  end
end
