# Puma configuration for Weby

lib_dir = File.expand_path('../lib', __dir__)
$LOAD_PATH.unshift(lib_dir) unless $LOAD_PATH.include?(lib_dir)

# Threads per worker
threads_count = ENV.fetch('RAILS_MAX_THREADS', 5).to_i
threads threads_count, threads_count

# Environment
environment ENV.fetch('RAILS_ENV', 'development')

# Bind port (HTTPS when PUMA_SSL_ENABLED=true or PUMA_SSL_CERT/KEY are set, HTTP otherwise)
app_port = ENV.fetch('PORT', 3000)
ssl_enabled = ENV['PUMA_SSL_ENABLED'].to_s.strip == 'true'
ssl_cert = ENV['PUMA_SSL_CERT'].to_s.strip
ssl_key = ENV['PUMA_SSL_KEY'].to_s.strip

if ssl_enabled
  ssl_cert = '/etc/weby/ssl/server.crt' if ssl_cert.empty?
  ssl_key = '/etc/weby/ssl/server.key' if ssl_key.empty?
elsif ssl_cert.empty? != ssl_key.empty?
  raise 'Both PUMA_SSL_CERT and PUMA_SSL_KEY must be set to enable Puma TLS'
end

if !ssl_cert.empty? && !ssl_key.empty?
  ssl_opts = {
    cert: ssl_cert,
    key: ssl_key,
    verify_mode: ENV.fetch('PUMA_SSL_VERIFY_MODE', 'none'),
    no_tlsv1_1: true
  }
  ssl_ca = ENV['PUMA_SSL_CA'].to_s.strip
  ssl_opts[:ca] = ssl_ca unless ssl_ca.empty?
  ssl_bind '0.0.0.0', app_port, ssl_opts
else
  port app_port
end

# Clustered mode (workers) for production
workers_count = ENV.fetch('WEB_CONCURRENCY', 2).to_i
if ENV['RAILS_ENV'] == 'production' && workers_count > 1
  workers workers_count
  preload_app!

  before_worker_boot do
    # Worker specific setup for Rails
    ActiveRecord::Base.establish_connection if defined?(ActiveRecord)
  end

  unless ENV['PUMA_WORKER_MAX_RAM_MB'].to_s.strip == '0'
    plugin :worker_memory_monitor
  end
end

plugin :tmp_restart
