# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Weby::ImportContext do
  it 'maps repository, menu, news, and banner IDs independently per instance' do
    ctx_a = described_class.new
    ctx_b = described_class.new

    ctx_a.register_repository(10, 101)
    ctx_b.register_repository(10, 202)
    ctx_a.register_menu(5, 501)
    ctx_b.register_menu(5, 602)
    ctx_a.register_news(7, 701)
    ctx_b.register_banner(9, 902)

    expect(ctx_a.resolve_repository(10)).to eq('101')
    expect(ctx_b.resolve_repository('10')).to eq('202')
    expect(ctx_a.resolve_menu(5)).to eq('501')
    expect(ctx_b.resolve_menu(5)).to eq('602')
    expect(ctx_a.resolve_news(7)).to eq('701')
    expect(ctx_b.resolve_news(7)).to be_nil
    expect(ctx_b.resolve_banner(9)).to eq('902')
    expect(ctx_a.resolve_banner(9)).to be_nil
  end

  it 'preserves isolation across concurrent threads' do
    results = Array.new(2)
    threads = [0, 1].map do |idx|
      Thread.new do
        ctx = described_class.new
        100.times do |n|
          ctx.register_repository(n, (idx + 1) * 1000 + n)
          Thread.pass
        end
        results[idx] = (0...100).all? { |n| ctx.resolve_repository(n) == ((idx + 1) * 1000 + n).to_s }
      end
    end

    threads.each(&:join)
    expect(results).to eq([true, true])
  end
end
