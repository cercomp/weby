crumb :short_urls do
  link t('extensions.shortener.name'), site_admin_short_urls_path
end

crumb :short_urls_new do
  link t('breadcrumbs.new_short_url'), new_site_admin_short_url_path
  parent :short_urls
end

crumb :short_urls_edit do |short_url|
  link "#{t('breadcrumbs.edit')} #{short_url.code}", edit_site_admin_short_url_path(short_url)
  parent :short_urls
end

crumb :short_urls_search do |search|
  link "#{t('breadcrumbs.search')}/ #{search}"
  parent :short_urls
end
