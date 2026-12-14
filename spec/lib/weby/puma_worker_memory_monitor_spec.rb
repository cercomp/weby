# frozen_string_literal: true

require 'spec_helper'
require 'yaml'
require 'puma'
require 'puma/configuration'
require 'puma/plugin'

RSpec.describe 'BUG-20261214-IJNV: Docker memory limits and Puma 8 worker RSS recycling' do
  let(:root_dir) { File.expand_path('../../..', __dir__) }
  let(:compose_path) { File.join(root_dir, 'docker', 'docker-compose.yml') }
  let(:dockerfile_path) { File.join(root_dir, 'docker', 'Dockerfile') }
  let(:env_example_path) { File.join(root_dir, 'docker', '.env.example') }
  let(:puma_config_path) { File.join(root_dir, 'config', 'puma.rb') }

  describe 'reproduction: container memory isolation and runtime guardrails' do
    it 'configures cgroup memory limits for weby (6G), worker (4G) and redis (1G) in docker/docker-compose.yml' do
      compose = YAML.load_file(compose_path)

      expect(compose.dig('services', 'weby', 'deploy', 'resources', 'limits', 'memory')).to eq('${APP_MEMORY_LIMIT:-6G}')
      expect(compose.dig('services', 'worker', 'deploy', 'resources', 'limits', 'memory')).to eq('${WORKER_MEMORY_LIMIT:-4G}')
      expect(compose.dig('services', 'redis', 'deploy', 'resources', 'limits', 'memory')).to eq('${REDIS_MEMORY_LIMIT:-1G}')
    end

    it 'sets MALLOC_ARENA_MAX=2 in docker/docker-compose.yml and docker/Dockerfile' do
      compose = YAML.load_file(compose_path)
      common_env = compose.dig('x-weby-common', 'environment') || {}
      dockerfile = File.read(dockerfile_path)

      expect(common_env['MALLOC_ARENA_MAX']).to eq('${MALLOC_ARENA_MAX:-2}')
      expect(dockerfile).to match(/^ENV\s+MALLOC_ARENA_MAX=2\b/)
    end

    it 'documents memory and Puma RSS variables in docker/.env.example' do
      env_example = File.read(env_example_path)

      expect(env_example).to include('APP_MEMORY_LIMIT')
      expect(env_example).to include('WORKER_MEMORY_LIMIT')
      expect(env_example).to include('MALLOC_ARENA_MAX')
      expect(env_example).to include('PUMA_WORKER_MAX_RAM_MB')
    end

    it 'loads worker_memory_monitor plugin in Puma 8 production cluster mode' do
      original_env = {
        'RAILS_ENV' => ENV['RAILS_ENV'],
        'WEB_CONCURRENCY' => ENV['WEB_CONCURRENCY'],
        'PUMA_WORKER_MAX_RAM_MB' => ENV['PUMA_WORKER_MAX_RAM_MB']
      }

      begin
        ENV['RAILS_ENV'] = 'production'
        ENV['WEB_CONCURRENCY'] = '2'
        ENV.delete('PUMA_WORKER_MAX_RAM_MB')

        config = Puma::Configuration.new({ config_files: [puma_config_path] })
        config.load
        config.clamp

        plugin_class = Puma::Plugins.find('worker_memory_monitor')
        loaded_plugins = config.plugins.instance_variable_get(:@instances)
        expect(plugin_class).to be < Puma::Plugin
        expect(loaded_plugins.any? { |inst| inst.is_a?(plugin_class) }).to be(true)
      ensure
        original_env.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
      end
    end
  end

  describe 'regression: Weby::PumaWorkerMemoryMonitor behavior' do
    let(:monitor_file) { File.join(root_dir, 'lib', 'weby', 'puma_worker_memory_monitor.rb') }

    before do
      require monitor_file
    end

    it 'parses VmRSS in kB from /proc/<pid>/status content and returns nil when missing' do
      sample_status = <<~STATUS
        Name:\truby
        VmPeak:\t22844596 kB
        VmRSS:\t2621440 kB
        RssAnon:\t2500000 kB
      STATUS

      expect(Weby::PumaWorkerMemoryMonitor.parse_vm_rss_kb(sample_status)).to eq(2_621_440)
      expect(Weby::PumaWorkerMemoryMonitor.read_rss_mb(999_999_999)).to be_nil
    end

    it 'does not signal workers below max_ram_mb or workers not yet booted' do
      signals = []
      logs = []
      stats = {
        worker_status: [
          { pid: 101, index: 0, booted: true },
          { pid: 102, index: 1, booted: false }
        ]
      }
      rss_by_pid = { 101 => 1800.0, 102 => 3200.0 }

      monitor = Weby::PumaWorkerMemoryMonitor.new(
        max_ram_mb: 2560,
        rss_reader: ->(pid) { rss_by_pid[pid] },
        killer: ->(sig, pid) { signals << [sig, pid] },
        logger: ->(msg) { logs << msg }
      )

      monitor.check_once(stats)

      expect(signals).to be_empty
    end

    it 'recycles at most one booted worker per cycle using SIGTERM, picking the highest RSS first' do
      signals = []
      logs = []
      now = Time.utc(2026, 12, 14, 6, 10, 0)
      stats = {
        worker_status: [
          { pid: 201, index: 0, booted: true },
          { pid: 202, index: 1, booted: true }
        ]
      }
      rss_by_pid = { 201 => 2700.0, 202 => 3400.0 }

      monitor = Weby::PumaWorkerMemoryMonitor.new(
        max_ram_mb: 2560,
        kill_after_seconds: 30,
        rss_reader: ->(pid) { rss_by_pid[pid] },
        killer: ->(sig, pid) { signals << [sig, pid] },
        logger: ->(msg) { logs << msg },
        clock: -> { now }
      )

      monitor.check_once(stats)

      expect(signals).to eq([['TERM', 202]])
      expect(logs.first).to include('pid=202').and include('TERM')
    end

    it 'escalates to SIGKILL when a previously termed worker remains over limit past kill_after_seconds' do
      signals = []
      now = Time.utc(2026, 12, 14, 6, 10, 0)
      stats = {
        worker_status: [
          { pid: 301, index: 0, booted: true },
          { pid: 302, index: 1, booted: true }
        ]
      }
      rss_by_pid = { 301 => 1400.0, 302 => 3100.0 }

      monitor = Weby::PumaWorkerMemoryMonitor.new(
        max_ram_mb: 2560,
        kill_after_seconds: 30,
        rss_reader: ->(pid) { rss_by_pid[pid] },
        killer: ->(sig, pid) { signals << [sig, pid] },
        logger: ->(_) {},
        clock: -> { now }
      )

      monitor.check_once(stats)
      expect(signals).to eq([['TERM', 302]])

      now += 15
      monitor.check_once(stats)
      expect(signals).to eq([['TERM', 302]])

      now += 20
      monitor.check_once(stats)
      expect(signals).to eq([['TERM', 302], ['KILL', 302]])
    end

    it 'disables monitoring when max_ram_mb is 0 and tolerates Errno::ESRCH gracefully' do
      signals = []
      stats = { worker_status: [{ pid: 401, index: 0, booted: true }] }

      disabled = Weby::PumaWorkerMemoryMonitor.new(
        max_ram_mb: 0,
        rss_reader: ->(_) { 9999.0 },
        killer: ->(sig, pid) { signals << [sig, pid] },
        logger: ->(_) {}
      )
      disabled.check_once(stats)
      expect(signals).to be_empty

      resilient = Weby::PumaWorkerMemoryMonitor.new(
        max_ram_mb: 2560,
        rss_reader: ->(_) { 4000.0 },
        killer: ->(_sig, _pid) { raise Errno::ESRCH },
        logger: ->(_) {}
      )
      expect { resilient.check_once(stats) }.not_to raise_error
    end

    it 'does not activate the plugin in config/puma.rb when PUMA_WORKER_MAX_RAM_MB=0' do
      original_env = {
        'RAILS_ENV' => ENV['RAILS_ENV'],
        'WEB_CONCURRENCY' => ENV['WEB_CONCURRENCY'],
        'PUMA_WORKER_MAX_RAM_MB' => ENV['PUMA_WORKER_MAX_RAM_MB']
      }

      begin
        ENV['RAILS_ENV'] = 'production'
        ENV['WEB_CONCURRENCY'] = '2'
        ENV['PUMA_WORKER_MAX_RAM_MB'] = '0'

        config = Puma::Configuration.new({ config_files: [puma_config_path] })
        config.load
        config.clamp

        plugin_class = Puma::Plugins.find('worker_memory_monitor')
        loaded_plugins = config.plugins.instance_variable_get(:@instances)
        expect(loaded_plugins.any? { |inst| inst.is_a?(plugin_class) }).to be(false)
      ensure
        original_env.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
      end
    end
  end
end
