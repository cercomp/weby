#!/bin/sh
set -e

if [ "${PUMA_SSL_ENABLED:-false}" = "true" ]; then
  export PUMA_SSL_CERT="${PUMA_SSL_CERT:-/etc/weby/ssl/server.crt}"
  export PUMA_SSL_KEY="${PUMA_SSL_KEY:-/etc/weby/ssl/server.key}"

  ruby -ropenssl -rfileutils -e '
    cert_path = ENV.fetch("PUMA_SSL_CERT")
    key_path = ENV.fetch("PUMA_SSL_KEY")
    dir = File.dirname(cert_path)
    FileUtils.mkdir_p(dir)
    FileUtils.mkdir_p(File.dirname(key_path))

    File.open(File.join(dir, ".ssl.lock"), File::CREAT | File::RDWR, 0o600) do |lock|
      lock.flock(File::LOCK_EX)
      next if File.size?(cert_path) && File.size?(key_path)

      key = OpenSSL::PKey::RSA.new(2048)
      cert = OpenSSL::X509::Certificate.new
      cert.version = 2
      cert.serial = OpenSSL::BN.rand(63)
      cn = ENV.fetch("PUMA_SSL_CN", "weby-backend")
      subject = OpenSSL::X509::Name.new([["CN", cn]])
      cert.subject = subject
      cert.issuer = subject
      cert.public_key = key.public_key
      cert.not_before = Time.now - 60
      cert.not_after = Time.now + (10 * 365 * 24 * 60 * 60)

      ef = OpenSSL::X509::ExtensionFactory.new
      ef.subject_certificate = cert
      ef.issuer_certificate = cert
      san = ENV.fetch("PUMA_SSL_SAN", "DNS:localhost,IP:127.0.0.1")
      cert.add_extension(ef.create_extension("basicConstraints", "CA:FALSE", true))
      cert.add_extension(ef.create_extension("keyUsage", "digitalSignature,keyEncipherment", true))
      cert.add_extension(ef.create_extension("extendedKeyUsage", "serverAuth", false))
      cert.add_extension(ef.create_extension("subjectAltName", san, false))
      cert.sign(key, OpenSSL::Digest::SHA256.new)

      tmp_key = "#{key_path}.tmp.#{$$}"
      tmp_cert = "#{cert_path}.tmp.#{$$}"
      File.open(tmp_key, File::WRONLY | File::CREAT | File::TRUNC, 0o600) { |f| f.write(key.to_pem) }
      File.open(tmp_cert, File::WRONLY | File::CREAT | File::TRUNC, 0o644) { |f| f.write(cert.to_pem) }
      File.rename(tmp_key, key_path)
      File.rename(tmp_cert, cert_path)
    end
  '
fi

exec "$@"
