# frozen_string_literal: true

require 'ipaddr'
require 'net/http'
require 'openssl'
require 'resolv'
require 'timeout'
require 'uri'
require 'erb'

module Weby
  class SafeFrameFetcher
    class Error < StandardError; end
    class InvalidUrlError < Error; end
    class BlockedAddressError < Error; end
    class TooManyRedirectsError < Error; end
    class UnsupportedContentTypeError < Error; end
    class ResponseTooLargeError < Error; end
    class TimeoutError < Error; end
    class FetchError < Error; end

    ALLOWED_SCHEMES = %w[http https].freeze
    ALLOWED_CONTENT_TYPES = %w[text/html text/plain application/xhtml+xml].freeze
    MAX_REDIRECTS = 3
    OPEN_TIMEOUT = 3
    READ_TIMEOUT = 5
    MAX_BODY_BYTES = 2 * 1024 * 1024 # 2 MB

    BLOCKED_CIDRS = [
      # IPv4 non-public / reserved / cloud metadata
      '0.0.0.0/8',
      '10.0.0.0/8',
      '100.64.0.0/10',
      '127.0.0.0/8',
      '169.254.0.0/16',
      '172.16.0.0/12',
      '192.0.0.0/24',
      '192.0.2.0/24',
      '192.168.0.0/16',
      '198.18.0.0/15',
      '198.51.100.0/24',
      '203.0.113.0/24',
      '224.0.0.0/4',
      '240.0.0.0/4',
      # IPv6 non-public / reserved
      '::/128',
      '::1/128',
      'fc00::/7',
      'fe80::/10',
      'ff00::/8',
      '2001:db8::/32'
    ].map { |cidr| IPAddr.new(cidr) }.freeze

    RESTRICTIVE_CSP = "sandbox; default-src 'none'; style-src 'unsafe-inline'; img-src https: http: data:; base-uri 'none'; form-action 'none'"

    Result = Struct.new(:body, :content_type, :final_url, keyword_init: true)

    def self.fetch(raw_url, **options)
      new(**options).fetch(raw_url)
    end

    def self.public_ip?(address)
      ip = address.is_a?(IPAddr) ? address : IPAddr.new(address.to_s)
      ip = ip.native if ip.ipv4_mapped?
      BLOCKED_CIDRS.none? { |cidr| cidr.include?(ip) }
    rescue IPAddr::InvalidAddressError
      false
    end

    def self.sanitize_html(raw_html)
      html = raw_html.to_s.encode('UTF-8', invalid: :replace, undef: :replace, replace: '')

      begin
        require 'loofah' unless defined?(Loofah)
        Loofah.fragment(html).scrub!(:prune).to_s
      rescue LoadError
        # Fallback defensivo caso Loofah nao esteja disponivel
        ERB::Util.html_escape(html)
      end
    end

    def initialize(
      resolver: method(:default_resolve),
      http_factory: method(:default_http_factory),
      allowed_hosts: nil,
      max_redirects: MAX_REDIRECTS,
      max_bytes: MAX_BODY_BYTES,
      open_timeout: OPEN_TIMEOUT,
      read_timeout: READ_TIMEOUT
    )
      @resolver = resolver
      @http_factory = http_factory
      @allowed_hosts = allowed_hosts.nil? ? env_allowed_hosts : Array(allowed_hosts).map { |h| h.to_s.downcase.strip }.reject(&:empty?)
      @max_redirects = max_redirects
      @max_bytes = max_bytes
      @open_timeout = open_timeout
      @read_timeout = read_timeout
    end

    def fetch(raw_url)
      current_uri = parse_and_validate_uri(raw_url)
      redirects = 0

      loop do
        pinned_ip = resolve_and_validate_ip!(current_uri.host)
        response = perform_request(current_uri, pinned_ip)

        if response.is_a?(Net::HTTPRedirection)
          redirects += 1
          raise TooManyRedirectsError, 'Limite de redirecionamentos excedido' if redirects > @max_redirects

          location = response['location']
          raise InvalidUrlError, 'Redirecionamento sem destino' if location.nil? || location.strip.empty?

          current_uri = parse_and_validate_uri(URI.join(current_uri.to_s, location.strip).to_s)
          next
        end

        validate_content_type!(response['content-type'])
        body = read_limited_body(response)
        return Result.new(
          body: body,
          content_type: response['content-type'].to_s,
          final_url: current_uri.to_s
        )
      end
    rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error => e
      raise TimeoutError, "Tempo limite excedido: #{e.message}"
    rescue Errno::ECONNREFUSED, Errno::EHOSTUNREACH, Errno::ENETUNREACH, SocketError, EOFError, OpenSSL::SSL::SSLError => e
      raise FetchError, "Falha ao buscar URL: #{e.message}"
    end

    private

    def env_allowed_hosts
      raw = ENV['FRAME_PROXY_ALLOWED_HOSTS'].to_s
      raw.split(',').map { |h| h.strip.downcase }.reject(&:empty?)
    end

    def parse_and_validate_uri(raw_url)
      raise InvalidUrlError, 'URL ausente' unless raw_url.is_a?(String)
      raise InvalidUrlError, 'URL inválida' if raw_url.empty? || raw_url.match?(/[\x00-\x1f\x7f]/)

      uri = URI.parse(raw_url)
      raise InvalidUrlError, 'Esquema não permitido' unless ALLOWED_SCHEMES.include?(uri.scheme&.downcase)
      raise InvalidUrlError, 'Credenciais na URL não são permitidas' unless uri.userinfo.nil?
      raise InvalidUrlError, 'Host ausente' if uri.host.nil? || uri.host.strip.empty?

      host = normalize_host(uri.host)
      validate_allowed_host!(host)
      uri
    rescue URI::InvalidURIError
      raise InvalidUrlError, 'URL malformada'
    end

    def normalize_host(host)
      host.delete_prefix('[').delete_suffix(']').downcase.strip
    end

    def validate_allowed_host!(host)
      return if @allowed_hosts.empty?

      allowed = @allowed_hosts.any? { |pattern| host == pattern || host.end_with?(".#{pattern}") }
      raise BlockedAddressError, 'Host fora da lista permitida' unless allowed
    end

    def resolve_and_validate_ip!(raw_host)
      host = normalize_host(raw_host)

      addresses =
        begin
          [IPAddr.new(host).to_s]
        rescue IPAddr::InvalidAddressError
          Array(@resolver.call(host))
        end

      raise BlockedAddressError, 'Não foi possível resolver o host' if addresses.empty?

      parsed_ips = addresses.map do |addr|
        ip = IPAddr.new(addr.to_s)
        raise BlockedAddressError, 'Endereço IP não público bloqueado' unless self.class.public_ip?(ip)

        ip
      end

      parsed_ips.first.to_s
    rescue IPAddr::InvalidAddressError
      raise BlockedAddressError, 'Endereço IP inválido'
    end

    def perform_request(uri, pinned_ip)
      http = @http_factory.call(uri, pinned_ip)
      http.open_timeout = @open_timeout
      http.read_timeout = @read_timeout
      http.use_ssl = (uri.scheme.downcase == 'https')
      http.ipaddr = pinned_ip if http.respond_to?(:ipaddr=)

      request = Net::HTTP::Get.new(uri.request_uri)
      request['User-Agent'] = 'WebyFrameProxy/1.0'
      request['Accept'] = ALLOWED_CONTENT_TYPES.join(', ')

      http.start do |conn|
        conn.request(request) do |response|
          unless response.is_a?(Net::HTTPRedirection)
            validate_content_type!(response['content-type'])
            read_limited_body_into!(response)
          end
          return response
        end
      end
    end

    def validate_content_type!(header)
      return if header.nil? || header.strip.empty?

      mime = header.split(';', 2).first.to_s.strip.downcase
      return if ALLOWED_CONTENT_TYPES.include?(mime)

      raise UnsupportedContentTypeError, "Tipo de conteúdo não suportado: #{mime}"
    end

    def read_limited_body_into!(response)
      content_length = response['content-length']
      if content_length && content_length.to_i > @max_bytes
        raise ResponseTooLargeError, 'Resposta excede o limite máximo permitido'
      end

      buffer = +''
      response.read_body do |chunk|
        buffer << chunk
        raise ResponseTooLargeError, 'Resposta excede o limite máximo permitido' if buffer.bytesize > @max_bytes
      end
      response.instance_variable_set(:@weby_safe_body, buffer)
    end

    def read_limited_body(response)
      if response.instance_variable_defined?(:@weby_safe_body)
        response.instance_variable_get(:@weby_safe_body)
      else
        body = response.body.to_s
        raise ResponseTooLargeError, 'Resposta excede o limite máximo permitido' if body.bytesize > @max_bytes

        body
      end
    end

    def default_resolve(host)
      Resolv.getaddresses(host)
    end

    def default_http_factory(uri, _pinned_ip)
      Net::HTTP.new(uri.host, uri.port)
    end
  end
end
