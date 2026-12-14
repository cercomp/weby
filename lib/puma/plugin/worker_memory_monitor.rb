# frozen_string_literal: true

require 'puma/plugin'
require_relative '../../weby/puma_worker_memory_monitor'

Puma::Plugin.create do
  def start(launcher)
    logger = ->(msg) { launcher.log_writer.log(msg) }
    monitor = Weby::PumaWorkerMemoryMonitor.from_env(logger: logger)
    return unless monitor.enabled?

    logger.call(
      "[PumaWorkerMemoryMonitor] Started max_ram=#{monitor.max_ram_mb}MB " \
      "interval=#{monitor.check_interval_seconds}s kill_after=#{monitor.kill_after_seconds}s"
    )

    in_background do
      loop do
        sleep monitor.check_interval_seconds
        monitor.check_once(launcher.stats)
      rescue StandardError => e
        logger.call("[PumaWorkerMemoryMonitor] Check error: #{e.class} - #{e.message}")
      end
    end
  end
end
