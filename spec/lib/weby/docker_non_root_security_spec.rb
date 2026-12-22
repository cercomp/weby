# frozen_string_literal: true

RSpec.describe 'Docker non-root container hardening' do
  let(:root_dir) { File.expand_path('../../..', __dir__) }
  let(:dockerfile) { File.read(File.join(root_dir, 'docker/Dockerfile')) }
  let(:compose) { File.read(File.join(root_dir, 'docker/docker-compose.yml')) }

  it 'runs the production image as dedicated non-root user 10001:10001' do
    expect(dockerfile).to include('groupadd --system --gid 10001 weby')
    expect(dockerfile).to include('useradd --system --uid 10001 --gid weby')
    expect(dockerfile).to match(/^USER\s+10001:10001$/)
  end

  it 'grants write ownership only to runtime directories (not /opt/weby root)' do
    expect(dockerfile).to include('chown -R weby:weby /opt/weby/tmp /opt/weby/log /etc/weby/ssl /home/weby')
    expect(dockerfile).not_to match(/chown\s+-R\s+weby:weby\s+\/opt\/weby\s*$/)
  end

  it 'enforces no-new-privileges and cap_drop ALL in docker-compose.yml' do
    expect(compose).to include('no-new-privileges:true')
    expect(compose).to include('cap_drop:')
    expect(compose).to include('- ALL')
  end
end
