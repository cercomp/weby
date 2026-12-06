# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Weby::Subdomain do
  after do
    Weby::Current.reset
  end

  def build_request(host)
    ActionDispatch::TestRequest.create('HTTP_HOST' => host)
  end

  it 'resolves site domains independently across concurrent threads without cross-contamination' do
    allow(Weby::Settings::Weby).to receive(:domain).and_return('ufg.br')
    allow(Weby::Settings::Weby).to receive(:sites_index).and_return('')
    allow(Weby::Settings::Weby).to receive(:root_site).and_return('')

    barrier = Queue.new
    results = {}

    t1 = Thread.new do
      req = build_request('portal-a.ufg.br')
      described_class.matches?(req)
      barrier.push(:t1_ready)
      sleep 0.02
      results[:t1_env] = described_class.site_id(req)
      results[:t1_current] = described_class.site_id
    end

    t2 = Thread.new do
      barrier.pop
      req = build_request('portal-b.ufg.br')
      described_class.matches?(req)
      results[:t2_env] = described_class.site_id(req)
      results[:t2_current] = described_class.site_id
    end

    [t1, t2].each(&:join)

    expect(results[:t1_env]).to eq('portal-a')
    expect(results[:t1_current]).to eq('portal-a')
    expect(results[:t2_env]).to eq('portal-b')
    expect(results[:t2_current]).to eq('portal-b')
  end

  it 'isolates Weby::Cache.request per thread via Weby::Current' do
    results = {}
    t1 = Thread.new do
      Weby::Cache.request[:domain] = 'a.ufg.br'
      sleep 0.02
      results[:t1] = Weby::Cache.request[:domain]
    end
    t2 = Thread.new do
      Weby::Cache.request[:domain] = 'b.ufg.br'
      results[:t2] = Weby::Cache.request[:domain]
    end
    [t1, t2].each(&:join)

    expect(results).to eq(t1: 'a.ufg.br', t2: 'b.ufg.br')
  end
end
