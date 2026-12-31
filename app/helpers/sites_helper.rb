# coding: utf-8
module SitesHelper

  def include_facebook_script
    if @fb_included.blank?
      @fb_included = true
      "<div id=\"fb-root\"></div>"+
      "<script async defer crossorigin=\"anonymous\" src=\"https://connect.facebook.net/#{current_locale == 'pt-BR' ? 'pt_BR' : 'en_US'}/sdk.js#xfbml=1&version=v10.0&appId=260966418946169&autoLogAppEvents=1\" nonce=\"rGWiLV7l\"></script>"
    else
      ""
    end.html_safe
  end


  def short_url_for_current_request
    return nil unless current_site

    canonical = Sites::ShortUrlsController.canonical_public_path(request.fullpath, request_host: request.host)
    targets = [canonical, request.fullpath, request.original_url].compact.uniq
    current_site.short_urls.available.where(target_url: targets).order(id: :asc).first
  end

  def ensure_share_sheet_assets
    return if @short_urls_js_included

    @short_urls_js_included = true
    content_for(:stylesheets, stylesheet_link_tag('short_urls'))
    content_for(:javascripts, javascript_include_tag('short_urls'))
  end

  def social_share_position_for(type)
    pos = current_site.respond_to?("#{type}_social_share_pos") ? current_site.send("#{type}_social_share_pos").to_s : ''
    %w[top middle bottom].include?(pos) ? pos : 'none'
  end

  def social_share_networks_for(type)
    return nil unless current_site.respond_to?("#{type}_social_share_networks")

    raw = current_site.send("#{type}_social_share_networks")
    return nil if raw.nil?

    Array(raw).map(&:to_s).reject(&:blank?).map { |net| net == 'twitter' ? 'x' : net }.uniq
  end

  def render_social_share type, obj
    return ''.html_safe if social_share_position_for(type) == 'none'

    ensure_share_sheet_assets

    existing = short_url_for_current_request
    short_url_value = existing ? existing.full_short_url(request.base_url) : ''
    share_title = obj.try(:title) || obj.try(:name) || current_site&.title.to_s
    url_helper = respond_to?(:main_app) ? main_app : self
    shorten_endpoint = url_helper.respond_to?(:site_shorten_url_path) ? url_helper.site_shorten_url_path : '/r/shorten'
    configured_networks = social_share_networks_for(type)

    share_icon = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' \
      '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/>' \
      '<line x1="8.59" y1="13.51" x2="15.42" y2="17.49"/><line x1="15.41" y1="6.51" x2="8.59" y2="10.49"/></svg>'.html_safe

    trigger_data = {
      weby_share_trigger: true,
      share_url: request.original_url.to_s.split('#', 2).first,
      share_path: request.path,
      share_title: share_title,
      share_short_url: short_url_value,
      share_shorten_endpoint: shorten_endpoint,
      label_heading: t('short_urls.share.heading', default: 'Compartilhar'),
      label_copy: t('short_urls.share.copy', default: 'Copiar'),
      label_copied: t('short_urls.share.copied', default: 'Copiado!'),
      label_generating: t('short_urls.share.generating', default: 'Gerando link curto...')
    }
    trigger_data[:share_channels] = configured_networks.join(',') unless configured_networks.nil?

    content_tag(:div, class: 'social-buttons') do
      content_tag(
        :button,
        type: 'button',
        class: 'weby-share-trigger',
        data: trigger_data
      ) do
        share_icon + content_tag(:span, t('short_urls.share.button', default: 'Compartilhar'))
      end
    end
  end

  def site_status_options
    [[t('active'), 'active'], [t('inactive'), 'inactive']]
  end

  def main_sites_list curr_site
    Site.where(parent_id: nil).order('name') - [curr_site]
  end

  def main_sites_options site
    main_sites_list(site).collect do |s|
      ["#{s.name} (#{s.title})#{ " [#{t('inactive')}]" if !s.active? }" ,s.id, {data: {name: s.name}}]
    end
  end

  def default_domain
    port = Weby::Cache.request[:port]
    Weby::Settings::Weby.domain || [Weby::Cache.request[:domain], port.to_i == 80 ? nil : port].compact.join(':')
  end

  def render_site_url site
    parts = site.url_parts
    placeholder = Site.human_attribute_name(:name)
    content_tag :div, class: 'form-group' do
      concat content_tag :label, 'URL'
      concat( content_tag(:div, class: 'url-preview') do
        concat content_tag(:span, parts[:site_name].present? ? parts[:site_name] : "[#{placeholder}].", class: 'site-domain', data: {placeholder: placeholder})
        concat content_tag(:span, parts[:parent_name], class: 'parent-domain')
        concat content_tag(:span, parts[:site_domain], class: 'domain', data: {default: parts[:default_domain]})
      end)
    end
  end

  def contrast_stylesheet_link url
    is_contrast_mode = current_user && current_user.preferences['contrast'].to_i == 1
    href = is_contrast_mode ? url : ''
    stylesheet_link_tag(href, class: "contrast-css #{'active' if is_contrast_mode}", data: {src: url})
  end

  def view_count_text site
    "#{number_with_delimiter site.view_count} #{t('sites.admin.views_count')} #{l Time.now, format: :medium}"
  end
end