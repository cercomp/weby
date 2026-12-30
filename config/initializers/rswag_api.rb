Rswag::Api.configure do |c|

  # Specify a root folder where Swagger JSON files are located
  # This is used by the Swagger middleware to serve requests for API descriptions
  # NOTE: If you're using rswag-specs to generate Swagger, you'll need to ensure
  # that it's configured to generate files in the same folder
  c.openapi_root = Rails.root.to_s + '/swagger'

  # Inject a lambda function to alter the returned Swagger prior to serialization
  # The function will have access to the rack env for the current request
  # For example, you could leverage this to dynamically assign the "host" property
  #
  c.swagger_filter = lambda do |swagger, env|
    scheme = env['rack.url_scheme'].presence || 'http'
    forwarded_proto = env['HTTP_X_FORWARDED_PROTO'].to_s.split(',').first&.strip
    scheme = forwarded_proto if forwarded_proto.present?
    host = env['HTTP_X_FORWARDED_HOST'].to_s.split(',').first&.strip.presence || env['HTTP_HOST']

    if host.present?
      current_url = "#{scheme}://#{host}"
      existing = Array(swagger['servers']).reject do |srv|
        srv.is_a?(Hash) && srv['url'].to_s.sub(%r{/\z}, '') == current_url
      end
      swagger['servers'] = [
        {
          'url' => current_url,
          'variables' => {
            'defaultHost' => { 'default' => host }
          }
        },
        *existing
      ]
    end
  end
end
