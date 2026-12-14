# frozen_string_literal: true

module Weby
  # Monitors Puma cluster workers via Linux /proc/<pid>/status (VmRSS) and
  # recycles at most one worker per cycle with graceful SIGTERM (escalating to
  # SIGKILL if the worker remains wedged over the RSS threshold).
  class PumaWorkerMemoryMonitor
    DEFAULT_MAX_RAM_MB = 2560
    DEFAULT_CHECK_INTERVAL_SECONDS = 15
    DEFAULT_KILL_AFTER_SECONDS = 30

    attr_reader :max_ram_mb, :check_interval_seconds, :kill_after_seconds

    def self.parse_vm_rss_kb(status_content)
      return nil if status_content.nil?

      match = status_content.match(/^VmRSS:\s+(\d+)\s+kB$/)
      match ? match[1].to_i : nil
    end

    def self.read_rss_mb(pid)
      kb = parse_vm_rss_kb(File.read("/proc/#{pid}/status"))
      kb ? kb / 1024.0 : nil
    rescue SystemCallError
      nil
    end

    def self.from_env(logger: nil)
      max_mb = ENV.key?('PUMA_WORKER_MAX_RAM_MB') ? ENV['PUMA_WORKER_MAX_RAM_MB'].to_i : DEFAULT_MAX_RAM_MB
      interval = ENV.fetch('PUMA_WORKER_RAM_CHECK_INTERVAL', DEFAULT_CHECK_INTERVAL_SECONDS).to_i
      kill_after = ENV.fetch('PUMA_WORKER_RAM_KILL_AFTER', DEFAULT_KILL_AFTER_SECONDS).to_i

      new(
        max_ram_mb: max_mb,
        check_interval_seconds: interval.positive? ? interval : DEFAULT_CHECK_INTERVAL_SECONDS,
        kill_after_seconds: kill_after.positive? ? kill_after : DEFAULT_KILL_AFTER_SECONDS,
        logger: logger
      )
    end

    def initialize(
      max_ram_mb: DEFAULT_MAX_RAM_MB,
      check_interval_seconds: DEFAULT_CHECK_INTERVAL_SECONDS,
      kill_after_seconds: DEFAULT_KILL_AFTER_SECONDS,
      rss_reader: nil,
      killer: nil,
      logger: nil,
      clock: nil
    )
      @max_ram_mb = max_ram_mb.to_i
      @check_interval_seconds = check_interval_seconds.to_i
      @kill_after_seconds = kill_after_seconds.to_i
      @rss_reader = rss_reader || method(:default_rss_reader)
      @killer = killer || ->(sig, pid) { Process.kill(sig, pid) }
      @logger = logger || ->(msg) { $stdout.puts(msg) }
      @clock = clock || -> { Time.now }
      @term_sent_at = {}
    end

    def enabled?
      @max_ram_mb.positive?
    end

    def check_once(stats)
      return nil unless enabled?
      return nil unless stats.is_a?(Hash)

      workers = stats[:worker_status] || stats['worker_status'] || []
      live_pids = workers.filter_map { |w| (w[:pid] || w['pid'])&.to_i }
      @term_sent_at.keep_if { |pid, _| live_pids.include?(pid) }

      now = @clock.call
      candidates = []

      workers.each do |worker|
        booted = worker.key?(:booted) ? worker[:booted] : worker['booted']
        next unless booted

        pid = (worker[:pid] || worker['pid']).to_i
        next unless pid.positive?

        rss_mb = @rss_reader.call(pid)
        next if rss_mb.nil?

        if rss_mb <= @max_ram_mb
          @term_sent_at.delete(pid)
          next
        end

        if (sent_at = @term_sent_at[pid])
          if (now - sent_at) >= @kill_after_seconds
            send_signal('KILL', pid, rss_mb, worker[:index] || worker['index'])
            @term_sent_at.delete(pid)
            return { action: :kill, pid: pid, rss_mb: rss_mb }
          end
          return nil
        end

        candidates << { pid: pid, rss_mb: rss_mb, index: worker[:index] || worker['index'] }
      end

      target = candidates.max_by { |c| c[:rss_mb] }
      return nil unless target

      if send_signal('TERM', target[:pid], target[:rss_mb], target[:index])
        @term_sent_at[target[:pid]] = now
        { action: :term, pid: target[:pid], rss_mb: target[:rss_mb] }
      end
    end

    private

    def default_rss_reader(pid)
      self.class.read_rss_mb(pid)
    end

    def send_signal(signal, pid, rss_mb, index)
      @logger.call(
        "[PumaWorkerMemoryMonitor] Recycling worker index=#{index} pid=#{pid} " \
        "rss=#{format('%.1f', rss_mb)}MB limit=#{@max_ram_mb}MB signal=#{signal}"
      )
      @killer.call(signal, pid)
      true
    rescue Errno::ESRCH
      @term_sent_at.delete(pid)
      false
    rescue Errno::EPERM
      false
    end
  end
end
