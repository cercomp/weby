# coding: utf-8
module AdminMenuHelper
  def build_admin_menu
    content = content_menu_items
    extensions = extensions_menu_items
    [].tap do |result|
      result << extensions[:first]
      content.each do |name, menu_item|
        result << extensions["before_#{name}".to_sym]
        result << menu_item
        result << extensions["after_#{name}".to_sym]
      end
      result << extensions[:last]
    end.flatten.compact.join.html_safe
  end

  def menu_item_to(title, url, active: nil)
    is_active = if !active.nil?
      active
    elsif url.to_s == '/admin' || (respond_to?(:main_app) && (url.to_s == main_app.site_admin_path || url.to_s == main_app.admin_path rescue false))
      request.path == '/admin' || request.path == '/admin/'
    else
      request.path.match?(%r{\A#{Regexp.escape(url.to_s)}(/|\z)})
    end
    content_tag :li, link_to(title, url), class: is_active ? 'active' : ''
  end

  def extension_active?(extension_name)
    ext = extension_name.to_s
    return true if params[:controller].to_s.start_with?("#{ext}/")

    case ext
    when 'journal'
      request.path.match?(%r{\A/admin/(?:journal|news|newsletters)\b})
    when 'calendar'
      request.path.match?(%r{\A/admin/(?:calendar|events)\b})
    when 'sticker'
      request.path.match?(%r{\A/admin/(?:sticker|banners)\b})
    when 'feedback'
      request.path.match?(%r{\A/admin/(?:feedback|messages|groups)\b})
    else
      request.path.match?(%r{\A/admin/#{Regexp.escape(ext)}\b})
    end
  end

  private

  def content_menu_items
    {}.tap do |result|
      result[:archives] = menu_item_to(fa_icon('file-image-o fw', text: t(".archives")), main_app.site_admin_repositories_path) if check_permission(Sites::Admin::RepositoriesController, [:index])
      result[:pages] = menu_item_to(fa_icon('file-text-o fw', text: t(".pages")), main_app.site_admin_pages_path) if check_permission(Sites::Admin::PagesController, [:index])
      result[:menus] = menu_item_to(fa_icon('bars fw', text: t(".menus")), main_app.site_admin_menus_path) if check_permission(Sites::Admin::MenusController, [:index])
      result[:short_urls] = menu_item_to(fa_icon('link fw', text: t('breadcrumbs.short_urls', default: 'URLs Curtas')), main_app.site_admin_short_urls_path) if check_permission(Sites::Admin::ShortUrlsController, [:index])
    end
  end

  #*Grouped by menu_position
  def extensions_menu_items
    {}.tap do |result|
      current_site.extensions.sort_by { |e| t("extensions.#{e.name}.name") }.each do |extension|
        position = Weby.extensions[extension.name.to_sym].menu_position
        result[position] ||= []
        result[position] << menu_item_to(
          fa_icon(extension_icon[extension.name.to_sym], text: t("extensions.#{extension.name}.name")),
          "/admin/#{extension.name}",
          active: extension_active?(extension.name)
        )
      end if check_permission(Sites::Admin::ExtensionsController, [:index])
    end
  end

  def extension_icon
    {
      journal: 'newspaper-o fw',
      calendar: 'calendar fw',
      sticker: 'image fw',
      feedback: 'at fw',
      gallery: 'book fw'
    }
  end
end
