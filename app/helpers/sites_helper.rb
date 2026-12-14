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
    return nil unless current_site&.has_extension('shortener')

    normalized_path = ShortUrl.normalize_target_url_value(request.fullpath, request_host: request.host)
    current_site.short_urls.available.where(target_url: [normalized_path, request.original_url]).order(id: :asc).first
  end

  def render_short_url_share_button(obj = nil)
    return '' unless current_site&.has_extension('shortener')

    unless @short_urls_js_included
      @short_urls_js_included = true
      content_for(:stylesheets, stylesheet_link_tag('short_urls'))
      content_for(:javascripts, javascript_include_tag('short_urls'))
    end

    existing = short_url_for_current_request
    if existing
      full_url = existing.full_short_url(request.base_url)
      content_tag(:div, class: 'short-url-share') do
        content_tag(
          :button,
          t('short_urls.share.copy_short_link', default: 'Copiar link curto'),
          type: 'button',
          class: 'weby-short-url-btn',
          data: {
            copy_short_url: full_url,
            copied_label: t('short_urls.share.copied', default: 'Link curto copiado!'),
            default_label: t('short_urls.share.copy_short_link', default: 'Copiar link curto')
          }
        )
      end
    elsif respond_to?(:current_user) && current_user.present? && check_permission(Sites::Admin::ShortUrlsController, [:new])
      url_helper = respond_to?(:main_app) ? main_app : self
      content_tag(:div, class: 'short-url-share') do
        content_tag(
          :button,
          t('short_urls.share.shorten_and_copy', default: 'Encurtar link'),
          type: 'button',
          class: 'weby-short-url-btn',
          data: {
            quick_shorten_endpoint: url_helper.quick_create_site_admin_short_urls_path,
            target_url: request.fullpath,
            target_title: obj.try(:title) || obj.try(:name) || current_site.title,
            copied_label: t('short_urls.share.copied', default: 'Link curto copiado!'),
            error_label: t('short_urls.share.error', default: 'Não foi possível encurtar o link.'),
            default_label: t('short_urls.share.shorten_and_copy', default: 'Encurtar link')
          }
        )
      end
    else
      ''
    end
  end

  def render_social_share type, obj
    html = '<div class="social-buttons">'
    if current_site.send("#{type}_social_share_networks".to_sym).to_a.include?('twitter')
      html += '<a href="https://twitter.com/share" data-size="large" class="twitter-share-button">Tweet</a>'
      html += "<script>!function(d,s,id){var js,fjs=d.getElementsByTagName(s)[0],p=/^http:/.test(d.location)?'http':'https';if(!d.getElementById(id)){js=d.createElement(s);js.id=id;js.src=p+'://platform.twitter.com/widgets.js';fjs.parentNode.insertBefore(js,fjs);}}(document, 'script', 'twitter-wjs');</script>"
    end
    if current_site.send("#{type}_social_share_networks".to_sym).to_a.include?('facebook')
      _href = request.original_url.gsub(/\?.*/, '')
      html += include_facebook_script
      html += "<div class=\"fb-like\" data-href=\"\" data-width=\"\" data-layout=\"button_count\" data-action=\"like\" data-size=\"large\" data-show-faces=\"true\" data-share=\"true\"></div>"
    end
    if current_site.send("#{type}_social_share_networks".to_sym).to_a.include?('whatsapp')
      domain = is_on_mobile? ? 'whatsapp://' : 'https://web.whatsapp.com/'
      existing_short = short_url_for_current_request
      share_target = existing_short ? existing_short.full_short_url(request.base_url) : request.original_url
      _url = %(#{domain}send?text=#{obj&.title || obj&.name}%0A#{Rack::Utils.escape(share_target)})
      html += content_tag(:div, link_to('WhatsApp', _url, target: :_blank), class: 'wtsp-share')
    end
    html += render_short_url_share_button(obj).to_s
    html += '</div>'
    html.html_safe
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