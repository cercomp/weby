# frozen_string_literal: true

require_relative '../../../lib/weby/role_permissions_sanitizer'

RSpec.describe Weby::RolePermissionsSanitizer do
  let(:root_dir) { File.expand_path('../../..', __dir__) }

  let(:allowed_rights) do
    [
      ['pages', { 'index' => { 'action' => 'index fronts' }, 'edit' => { 'action' => 'edit update toggle' } }],
      ['roles', { 'manage' => { 'action' => 'create index edit new show update' } }]
    ]
  end

  describe '.sanitize' do
    it 'keeps only allowlisted controllers and actions' do
      raw = {
        'pages' => %w[index fronts edit unknown_action],
        'evil_controller' => ['index']
      }

      expect(described_class.sanitize(raw, allowed_rights)).to eq(
        'pages' => %w[index fronts edit]
      )
    end

    it 'strips Ruby interpolation RCE payloads from permissions' do
      raw = {
        'pages' => [
          'index',
          '#{require \'base64\'; File.write(\'config/initializers/zzz_pwn.rb\', \'x\')}'
        ]
      }

      expect(described_class.sanitize(raw, allowed_rights)).to eq(
        'pages' => ['index']
      )
    end

    it 'returns empty hash for non-hash payloads' do
      expect(described_class.sanitize('malicious', allowed_rights)).to eq({})
      expect(described_class.sanitize(nil, allowed_rights)).to eq({})
    end

    it 'deduplicates and discards invalid identifiers even without explicit allowlist' do
      raw = {
        'pages' => ['index', 'index', 'edit;rm -rf /', '#{1+1}']
      }

      expect(described_class.sanitize(raw)).to eq(
        'pages' => ['index']
      )
    end
  end

  describe 'RCE chain removal guardrails' do
    it 'removes POST /admin/settings/exec route and Admin::SettingsController#exec action' do
      routes_src = File.read(File.join(root_dir, 'config/routes.rb'))
      settings_ctrl = File.read(File.join(root_dir, 'app/controllers/admin/settings_controller.rb'))
      settings_view = File.read(File.join(root_dir, 'app/views/admin/settings/index.html.erb'))

      expect(routes_src).not_to include("settings/exec")
      expect(settings_ctrl).not_to include('def exec')
      expect(settings_ctrl).not_to include('run_data_migration')
      expect(settings_view).not_to include("render 'exec'")
    end

    it 'removes eval() from manage_users, permissions, and news_events data migrations' do
      %w[
        db/data_migrations/manage_users.rb
        db/data_migrations/permissions.rb
        db/data_migrations/news_events.rb
      ].each do |rel_path|
        src = File.read(File.join(root_dir, rel_path))
        expect(src).not_to match(/\beval\(/), "expected #{rel_path} not to use eval()"
        expect(src).to include('Weby::SafeHashSerializer.parse')
      end
    end

    it 'sanitizes permissions in both Admin::RolesController and Sites::Admin::RolesController' do
      %w[
        app/controllers/admin/roles_controller.rb
        app/controllers/sites/admin/roles_controller.rb
      ].each do |rel_path|
        src = File.read(File.join(root_dir, rel_path))
        expect(src).to include('Weby::RolePermissionsSanitizer.sanitize')
      end
    end
  end
end
