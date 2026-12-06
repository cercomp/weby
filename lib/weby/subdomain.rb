module Weby
  class Subdomain
    include ActionDispatch::Http::URL

    def self.extract_subdomain(request, settings)
      if settings.domain.present? && request.host.end_with?(settings.domain)
        sub = request.host.sub(/\.?#{Regexp.escape(settings.domain)}(:\d+)?$/, '')
        sub.gsub(/^www\./, '')
      elsif request.host.match?(/\.localhost$/)
        request.host.sub(/\.?localhost$/, '').gsub(/^www\./, '')
      else
        tld_len = settings.tld_length.present? ? settings.tld_length.to_i : 1
        request.subdomain(tld_len).gsub(/^www\./, '')
      end
    end

    def self.resolve_domain(request)
      return nil unless request

      if request.respond_to?(:env) && request.env.key?('weby.site_domain')
        return request.env['weby.site_domain']
      end

      settings = Weby::Settings::Weby
      resolved = if ApplicationController.is_external_site?(request)
        request.host.gsub(/^www\./, '')
      else
        subdomain = extract_subdomain(request, settings)
        if subdomain.present? && subdomain != 'www'
          if settings.sites_index.present? && subdomain == settings.sites_index
            nil
          else
            subdomain
          end
        elsif settings.root_site.present?
          settings.root_site
        end
      end

      request.env['weby.site_domain'] = resolved if request.respond_to?(:env)
      resolved
    end

    def self.matches?(request)
      resolved = resolve_domain(request)
      Weby::Current.site_domain = resolved
      resolved.present?
    end

    def self.site_id(request = nil)
      if request && request.respond_to?(:env) && request.env.key?('weby.site_domain')
        return request.env['weby.site_domain']
      end

      Weby::Current.site_domain
    end

    def self.find_site(domain = nil)
      domain = site_id unless domain
      return nil if domain.blank?
      domain = domain.gsub(/^www\./, '')
      sites = domain.split('.')
      
      if sites.length == 2
        site = Site.where(parent_id: nil).find_by_name(sites[-1])
        site = site.subsites.active.find_by_name(sites[-2]) if site
      elsif sites.length == 1
        site = Site.active.where(parent_id: nil).find_by_name(sites[-1])
      end
      site if [1, 2].include? sites.length
    end

    def self.find_external_site(domain = nil)
      domain = site_id unless domain
      return nil if domain.blank?
      domain = domain.gsub(/^www\./, '')
      sites = domain.split('.')
      
      site = Site.active.where(parent_id: nil).find_by_name_and_domain(sites[0], sites[1..-1].join('.'))
    end
  end
end
