class Weby::Extension
  attr_accessor :name, :author, :version, :disabled, :settings, :menu_position

  def initialize(name, options = {})
    @name = name
    @author = options[:author]
    @version = Object.const_get(name.to_s.camelize)::VERSION
    @disabled = false
    @settings = options[:settings] || []
    @menu_position = options[:menu_position] || :last
  end

  # route matches ==========================
  def matches?(request)
    if !ApplicationController.is_external_site?(request)
      domain = Weby::Subdomain.resolve_domain(request)
      site = Weby::Subdomain.find_site(domain)
      site.has_extension(@name) if site
    else
      domain = ApplicationController.get_domain_external_site(request)
      site = Weby::Subdomain.find_external_site(domain)
      site.has_extension(@name) if site
    end
  end
end
