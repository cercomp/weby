# frozen_string_literal: true

require 'spec_helper'
require 'action_dispatch'
require 'active_support/all'
require 'active_support/key_generator'
require 'active_support/messages/rotation_configuration'
require File.expand_path('../../../lib/weby/subdomain', __dir__)

RSpec.describe 'External domain session cookie tld_length (Rails 8 CookieJar)' do
  let(:key_generator) do
    ActiveSupport::CachingKeyGenerator.new(
      ActiveSupport::KeyGenerator.new('test-secret-key-base' * 4, iterations: 1000)
    )
  end
  let(:rotations) { ActiveSupport::Messages::RotationConfiguration.new }

  def emit_session_cookie(host:, tld_length:)
    app = lambda do |env|
      req = ActionDispatch::Request.new(env)
      req.session_options[:tld_length] = tld_length if tld_length
      req.session[:user_id] = 42
      [200, { 'content-type' => 'text/plain' }, ['ok']]
    end

    store = ActionDispatch::Session::CookieStore.new(app, key: '_ufg_br_sess', domain: :all, tld_length: 2)
    cookies_middleware = ActionDispatch::Cookies.new(store)

    env = Rack::MockRequest.env_for(
      "https://#{host}/login",
      'action_dispatch.key_generator' => key_generator,
      'action_dispatch.signed_cookie_salt' => 'signed cookie',
      'action_dispatch.encrypted_cookie_salt' => 'encrypted cookie',
      'action_dispatch.encrypted_signed_cookie_salt' => 'signed encrypted cookie',
      'action_dispatch.cookies_serializer' => :json,
      'action_dispatch.cookies_rotations' => rotations
    )

    _status, headers, _body = cookies_middleware.call(env)
    headers['set-cookie'].to_s
  end

  it 'scopes session cookie to perm.go.gov.br instead of Public Suffix go.gov.br' do
    tld_len = Weby::Subdomain.cookie_tld_length('go.gov.br')
    expect(tld_len).to eq(4)

    header = emit_session_cookie(host: 'perm.go.gov.br', tld_length: tld_len)
    expect(header).to include('domain=perm.go.gov.br;')
    expect(header).not_to include('domain=go.gov.br;')
  end

  it 'preserves session cookie domain across www.perm.go.gov.br' do
    tld_len = Weby::Subdomain.cookie_tld_length('go.gov.br')
    header = emit_session_cookie(host: 'www.perm.go.gov.br', tld_length: tld_len)
    expect(header).to include('domain=perm.go.gov.br;')
  end

  it 'scopes session cookie to mostratenpo.cultura.go.gov.br' do
    tld_len = Weby::Subdomain.cookie_tld_length('cultura.go.gov.br')
    expect(tld_len).to eq(5)

    header = emit_session_cookie(host: 'mostratenpo.cultura.go.gov.br', tld_length: tld_len)
    expect(header).to include('domain=mostratenpo.cultura.go.gov.br;')
  end

  it 'scopes session cookie to meusite.com.br instead of Public Suffix com.br' do
    tld_len = Weby::Subdomain.cookie_tld_length('com.br')
    expect(tld_len).to eq(3)

    header = emit_session_cookie(host: 'meusite.com.br', tld_length: tld_len)
    expect(header).to include('domain=meusite.com.br;')
    expect(header).not_to include('domain=com.br;')
  end

  it 'handles blank, nil, and whitespace-padded domains safely' do
    expect(Weby::Subdomain.cookie_tld_length(nil)).to be_nil
    expect(Weby::Subdomain.cookie_tld_length('')).to be_nil
    expect(Weby::Subdomain.cookie_tld_length('   ')).to be_nil
    expect(Weby::Subdomain.cookie_tld_length(' .go.gov.br. ')).to eq(4)
  end

  it 'wires ApplicationController#set_tld_length to Weby::Subdomain.cookie_tld_length' do
    controller_src = File.read(File.expand_path('../../../app/controllers/application_controller.rb', __dir__))
    expect(controller_src).to match(/def set_tld_length.*?Weby::Subdomain\.cookie_tld_length\(current_site\.domain\)/m)
  end
end
