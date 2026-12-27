require 'open3'

module Weby
  # Optional ClamAV integration for asynchronous malware scanning of uploaded
  # files prior to promotion from staging/quarantine. Fails gracefully when
  # clamscan/clamdscan is not installed in the container image.
  class AntivirusScanner
    def self.binary
      return @binary unless @binary.nil?

      @binary = if system('which clamdscan > /dev/null 2>&1')
                  'clamdscan'
                elsif system('which clamscan > /dev/null 2>&1')
                  'clamscan'
                else
                  false
                end
    end

    def self.reset_cache!
      @binary = nil
    end

    def self.available?
      binary != false
    end

    # Returns { status: :clean | :infected | :skipped | :error, detail: String }
    def self.scan_file(path)
      return { status: :skipped, detail: 'clamav_not_installed' } unless available?
      return { status: :error, detail: 'file_not_found' } unless path.present? && File.file?(path)

      stdout, stderr, status = Open3.capture3(binary, '--no-summary', path)
      case status.exitstatus
      when 0
        { status: :clean, detail: stdout.to_s.strip }
      when 1
        { status: :infected, detail: stdout.to_s.strip.presence || 'malware_detected' }
      else
        { status: :error, detail: stderr.to_s.strip.presence || "exit_#{status.exitstatus}" }
      end
    end
  end
end
