# coding: utf-8
require 'spec_helper'

unless defined?(ApplicationRecord)
  class ApplicationRecord
    def self.belongs_to(*); end
    def self.validates(*); end
    def self.scope(*); end
    def self.create(*); end
  end
end

require_relative '../../app/models/error_log'

RSpec.describe ErrorLog do
  describe '.generate_error_code' do
    it 'uses date prefix and first 8 alphanumeric characters of request_id' do
      fixed_time = Time.new(2026, 12, 24, 11, 45, 0)
      code = described_class.generate_error_code('9f3a-1c7e-4b21-8899', time: fixed_time)

      expect(code).to eq('261224-9F3A1C7E')
    end

    it 'generates a random 8-char hex token when request_id is missing or too short' do
      fixed_time = Time.new(2026, 12, 24, 11, 45, 0)
      code = described_class.generate_error_code(nil, time: fixed_time)

      expect(code).to match(/\A261224-[0-9A-F]{8}\z/)
    end
  end

  describe '.truncate_text' do
    it 'returns the original text when within max_length' do
      expect(described_class.truncate_text('short', 10)).to eq('short')
    end

    it 'truncates and appends marker when exceeding max_length' do
      result = described_class.truncate_text('a' * 20, 10)
      expect(result).to eq("#{'a' * 10}... [truncated]")
    end
  end

  describe '.record_exception' do
    it 'never raises when persistence fails' do
      allow(described_class).to receive(:create).and_raise(StandardError, 'db down')
      request = double(
        request_id: 'abc12345-6789',
        request_method: 'GET',
        host_with_port: 'example.com',
        fullpath: '/broken',
        remote_ip: '127.0.0.1',
        user_agent: 'RSpec',
        filtered_parameters: { 'controller' => 'test' }
      )
      allow(request).to receive(:try) { |method_name| request.public_send(method_name) if request.respond_to?(method_name) }

      expect {
        result = described_class.record_exception(
          error_code: '261224-ABC12345',
          exception: RuntimeError.new('boom'),
          request: request,
          backtrace: ['app/controllers/test_controller.rb:10']
        )
        expect(result).to be_nil
      }.not_to raise_error
    end
  end
end
