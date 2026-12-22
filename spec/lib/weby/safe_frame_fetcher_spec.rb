# frozen_string_literal: true

require_relative '../../../lib/weby/safe_frame_fetcher'

RSpec.describe Weby::SafeFrameFetcher do
  let(:public_ip) { '93.184.216.34' }
  let(:root_dir) { File.expand_path('../../..', __dir__) }

  def build_fake_response(klass, body: '', headers: {})
    response = klass.new('1.1', '200', 'OK')
    headers.each { |k, v| response[k] = v }
    allow(response).to receive(:read_body) do |&block|
      if block
        block.call(body) unless body.empty?
      else
        body
      end
    end
    allow(response).to receive(:body).and_return(body)
    response
  end

  def build_fake_http(responses, captured_ipaddrs: [], captured_uris: [])
    idx = 0
    lambda do |uri, _pinned_ip|
      captured_uris << uri
      http = double('Net::HTTP')
      allow(http).to receive(:open_timeout=)
      allow(http).to receive(:read_timeout=)
      allow(http).to receive(:use_ssl=)
      allow(http).to receive(:ipaddr=) { |ip| captured_ipaddrs << ip }
      allow(http).to receive(:start) do |&block|
        conn = double('Net::HTTP::Conn')
        allow(conn).to receive(:request) do |_req, &req_block|
          resp = responses[idx]
          idx += 1
          raise resp if resp.is_a?(Exception)

          req_block.call(resp)
        end
        block.call(conn)
      end
      http
    end
  end

  describe '.public_ip?' do
    it 'allows public IPv4 and IPv6 addresses' do
      expect(described_class.public_ip?('93.184.216.34')).to be true
      expect(described_class.public_ip?('8.8.8.8')).to be true
      expect(described_class.public_ip?('2606:2800:220:1:248:1893:25c8:1946')).to be true
    end

    it 'blocks loopback, private, link-local, metadata, multicast, and IPv4-mapped IPv6 addresses' do
      blocked = %w[
        127.0.0.1
        127.255.255.254
        10.0.0.1
        172.16.0.1
        192.168.1.10
        169.254.169.254
        100.64.0.1
        0.0.0.0
        224.0.0.1
        ::1
        ::
        fc00::1
        fd12:3456::1
        fe80::1
        ff02::1
        ::ffff:127.0.0.1
        ::ffff:169.254.169.254
        ::ffff:10.0.0.5
        invalid-ip
      ]
      blocked.each do |addr|
        expect(described_class.public_ip?(addr)).to be(false), "expected #{addr} to be blocked"
      end
    end
  end

  describe '#fetch URL validation and SSRF protection' do
    it 'rejects disallowed schemes, multiline inputs, userinfo, and missing URLs' do
      invalid_urls = [
        nil,
        '',
        'ftp://example.com/file',
        'file:///etc/passwd',
        'javascript:alert(1)',
        'httpfoo://example.com',
        "http://example.com\nhttp://127.0.0.1",
        "http://example.com\r\nX-Injected: 1",
        'http://user:pass@example.com/',
        '/relative/path'
      ]

      invalid_urls.each do |url|
        expect do
          described_class.fetch(url, resolver: ->(_) { [public_ip] })
        end.to raise_error(Weby::SafeFrameFetcher::InvalidUrlError), "expected #{url.inspect} to fail"
      end
    end

    it 'blocks direct private/loopback/metadata hosts and IPv4-mapped IPv6 literals' do
      %w[
        http://127.0.0.1:8080/internal-status
        http://169.254.169.254/latest/meta-data/
        http://10.0.0.5/admin
        http://192.168.0.1/
        http://[::1]:8080/
        http://[::ffff:127.0.0.1]:8080/
      ].each do |url|
        expect do
          described_class.fetch(url, resolver: ->(_) { [public_ip] })
        end.to raise_error(Weby::SafeFrameFetcher::BlockedAddressError), "expected #{url} to be blocked"
      end
    end

    it 'blocks hostnames resolving to any non-public IP' do
      expect do
        described_class.fetch(
          'http://evil.example.com/',
          resolver: ->(_) { [public_ip, '127.0.0.1'] }
        )
      end.to raise_error(Weby::SafeFrameFetcher::BlockedAddressError)
    end

    it 'pins Net::HTTP ipaddr to the validated IP to prevent DNS rebinding' do
      captured_ipaddrs = []
      response = build_fake_response(
        Net::HTTPOK,
        body: '<p>Hello</p>',
        headers: { 'content-type' => 'text/html; charset=utf-8' }
      )

      result = described_class.fetch(
        'https://example.com/page',
        resolver: ->(_) { [public_ip] },
        http_factory: build_fake_http([response], captured_ipaddrs: captured_ipaddrs)
      )

      expect(captured_ipaddrs).to eq([public_ip])
      expect(result.body).to eq('<p>Hello</p>')
      expect(result.final_url).to eq('https://example.com/page')
    end

    it 're-validates redirects and blocks redirects to internal IPs' do
      redirect = build_fake_response(
        Net::HTTPFound,
        headers: { 'location' => 'http://127.0.0.1:8080/secret' }
      )

      expect do
        described_class.fetch(
          'http://example.com/start',
          resolver: ->(_) { [public_ip] },
          http_factory: build_fake_http([redirect])
        )
      end.to raise_error(Weby::SafeFrameFetcher::BlockedAddressError)
    end

    it 'enforces maximum redirect count' do
      redirect = build_fake_response(
        Net::HTTPFound,
        headers: { 'location' => 'http://example.com/loop' }
      )

      expect do
        described_class.fetch(
          'http://example.com/loop',
          resolver: ->(_) { [public_ip] },
          http_factory: build_fake_http([redirect, redirect, redirect, redirect]),
          max_redirects: 3
        )
      end.to raise_error(Weby::SafeFrameFetcher::TooManyRedirectsError)
    end

    it 'enforces optional allowed_hosts allowlist' do
      response = build_fake_response(
        Net::HTTPOK,
        body: '<p>OK</p>',
        headers: { 'content-type' => 'text/html' }
      )

      expect do
        described_class.fetch(
          'https://untrusted.example.org/',
          allowed_hosts: ['ufg.br'],
          resolver: ->(_) { [public_ip] },
          http_factory: build_fake_http([response])
        )
      end.to raise_error(Weby::SafeFrameFetcher::BlockedAddressError)

      result = described_class.fetch(
        'https://portal.ufg.br/',
        allowed_hosts: ['ufg.br'],
        resolver: ->(_) { [public_ip] },
        http_factory: build_fake_http([response])
      )
      expect(result.body).to eq('<p>OK</p>')
    end

    it 'rejects unsupported content types' do
      response = build_fake_response(
        Net::HTTPOK,
        body: 'PK...',
        headers: { 'content-type' => 'application/zip' }
      )

      expect do
        described_class.fetch(
          'http://example.com/file.zip',
          resolver: ->(_) { [public_ip] },
          http_factory: build_fake_http([response])
        )
      end.to raise_error(Weby::SafeFrameFetcher::UnsupportedContentTypeError)
    end

    it 'enforces maximum body size limit' do
      response = build_fake_response(
        Net::HTTPOK,
        body: 'A' * 100,
        headers: { 'content-type' => 'text/plain' }
      )

      expect do
        described_class.fetch(
          'http://example.com/big',
          resolver: ->(_) { [public_ip] },
          http_factory: build_fake_http([response]),
          max_bytes: 50
        )
      end.to raise_error(Weby::SafeFrameFetcher::ResponseTooLargeError)
    end

    it 'maps network timeouts to TimeoutError' do
      expect do
        described_class.fetch(
          'http://example.com/slow',
          resolver: ->(_) { [public_ip] },
          http_factory: build_fake_http([Net::ReadTimeout.new])
        )
      end.to raise_error(Weby::SafeFrameFetcher::TimeoutError)
    end
  end

  describe '.sanitize_html' do
    it 'removes executable script tags and inline event handlers' do
      dirty = '<div onclick="alert(1)"><script>alert(2)</script><a href="javascript:alert(3)">ok</a></div>'
      clean = described_class.sanitize_html(dirty)

      expect(clean).not_to include('<script')
      expect(clean).not_to include('onclick=')
      expect(clean).not_to include('javascript:')
    end
  end

  describe 'Sites::PagesController integration guardrails' do
    let(:controller_source) do
      File.read(File.join(root_dir, 'app/controllers/sites/pages_controller.rb'))
    end

    it 'removes URI.open and uses SafeFrameFetcher with restrictive CSP and nosniff' do
      expect(controller_source).not_to include('URI.open')
      expect(controller_source).to include('Weby::SafeFrameFetcher.fetch')
      expect(controller_source).to include('Weby::SafeFrameFetcher.sanitize_html')
      expect(controller_source).to include("Content-Security-Policy")
      expect(controller_source).to include("X-Content-Type-Options")
      expect(controller_source).to include('layout: false')
      expect(controller_source).to include('status: :unprocessable_entity')
    end
  end
end
