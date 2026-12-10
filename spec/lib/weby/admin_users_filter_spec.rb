# frozen_string_literal: true

require 'spec_helper'
require 'active_record'
require 'active_support/all'
require File.expand_path('../../../lib/weby/admin_users_filter', __dir__)

RSpec.describe Weby::AdminUsersFilter do
  class FakeWhereNotChain
    def initialize(rel)
      @rel = rel
    end

    def not(cond)
      @rel.record(:where_not, cond)
    end
  end

  class FakeRelation
    attr_reader :calls

    def initialize(calls = [], pick_result: [10, 2, 8, 2, 1])
      @calls = calls
      @pick_result = pick_result
    end

    def where(*args)
      return FakeWhereNotChain.new(self) if args.empty?

      record(:where, args)
    end

    def order(*args)
      record(:order, args)
    end

    def pick(*args)
      @calls << [:pick, args]
      @pick_result
    end

    def record(kind, payload)
      self.class.new(@calls + [[kind, payload]], pick_result: @pick_result)
    end
  end

  let(:base_relation) { FakeRelation.new }

  describe '.apply' do
    it 'filters global admins only' do
      res = described_class.apply(base_relation, role_filter: 'admin')
      expect(res.calls).to eq([[:where, [{ is_admin: true }]]])
    end

    it 'filters users with global roles using EXISTS (no duplicates)' do
      res = described_class.apply(base_relation, role_filter: 'global_role')
      expect(res.calls.size).to eq(1)
      expect(res.calls.first[1].first).to include('EXISTS', 'r.site_id IS NULL')
    end

    it 'filters users with site roles using EXISTS (no duplicates)' do
      res = described_class.apply(base_relation, role_filter: 'site_role')
      expect(res.calls.size).to eq(1)
      expect(res.calls.first[1].first).to include('EXISTS', 'r.site_id IS NOT NULL')
    end

    it 'filters users without any role excluding global admins via NOT EXISTS' do
      res = described_class.apply(base_relation, role_filter: 'no_role')
      expect(res.calls[0]).to eq([:where, [{ is_admin: false }]])
      expect(res.calls[1][1].first).to include('NOT EXISTS', 'roles_users')
    end

    it 'filters by account status (active, inactive, locked)' do
      active = described_class.apply(base_relation, status_filter: 'active')
      inactive = described_class.apply(base_relation, status_filter: 'inactive')
      locked = described_class.apply(base_relation, status_filter: 'locked')

      expect(active.calls).to eq([[:where_not, { confirmed_at: nil }]])
      expect(inactive.calls).to eq([[:where, [{ confirmed_at: nil }]]])
      expect(locked.calls).to eq([[:where_not, { locked_at: nil }]])
    end

    it 'filters by authentication source (ldap, shibboleth, local)' do
      ldap = described_class.apply(base_relation, auth_filter: 'ldap')
      shib = described_class.apply(base_relation, auth_filter: 'shibboleth')
      local = described_class.apply(base_relation, auth_filter: 'local')

      expect(ldap.calls.first[1][0]).to include('EXISTS', 'auth_sources')
      expect(ldap.calls.first[1][1]).to eq('ldap')
      expect(shib.calls.first[1][1]).to eq('shibboleth')
      expect(local.calls.first[1][0]).to include('NOT EXISTS', 'auth_sources')
    end

    it 'filters by site_id using EXISTS with integer bind parameter' do
      res = described_class.apply(base_relation, site_id: '10')
      expect(res.calls.size).to eq(1)
      expect(res.calls.first[1][0]).to include('EXISTS', 'r.site_id = ?')
      expect(res.calls.first[1][1]).to eq(10)
    end

    it 'filters by last_access_filter (never, recent_30d, inactive_90d)' do
      never = described_class.apply(base_relation, last_access_filter: 'never')
      recent = described_class.apply(base_relation, last_access_filter: 'recent_30d')
      inactive = described_class.apply(base_relation, last_access_filter: 'inactive_90d')

      expect(never.calls).to eq([[:where, [{ current_sign_in_at: nil, last_sign_in_at: nil }]]])
      expect(recent.calls.first[1][0]).to include('COALESCE(users.current_sign_in_at, users.last_sign_in_at) >= ?')
      expect(inactive.calls.first[1][0]).to include('COALESCE(users.current_sign_in_at, users.last_sign_in_at) < ?')
    end

    it 'matches full name (first_name + last_name) trimming whitespace' do
      res = described_class.apply(base_relation, search: '  Marcos Roberto  ')
      sql, binds = res.calls.first[1]
      expect(sql).to include("COALESCE(users.first_name, '') || ' ' || COALESCE(users.last_name, '')")
      expect(binds).to eq(text: '%Marcos Roberto%')
    end

    it 'combines multiple filters with AND chaining' do
      res = described_class.apply(
        base_relation,
        search: 'Carlos Eduardo',
        role_filter: 'site_role',
        status_filter: 'locked',
        auth_filter: 'ldap',
        site_id: '10',
        last_access_filter: 'recent_30d'
      )
      expect(res.calls.size).to eq(6)
    end

    it 'safely ignores invalid/unknown filter values without adding clauses' do
      res = described_class.apply(
        base_relation,
        role_filter: 'hacked',
        status_filter: 'unknown',
        auth_filter: 'kerberos',
        site_id: 'abc; DROP TABLE users;',
        last_access_filter: 'forever'
      )
      expect(res.calls).to be_empty
    end
  end

  describe '.apply_sort' do
    it 'whitelists sort columns and directions safely' do
      expect(described_class.sanitize_sort_column('encrypted_password')).to eq('id')
      expect(described_class.sanitize_sort_column('current_sign_in_at')).to eq('current_sign_in_at')
      expect(described_class.sanitize_direction('DROP')).to eq('asc')
      expect(described_class.sanitize_direction('DESC')).to eq('desc')
    end

    it 'places NULL last-access rows last when ordering by current_sign_in_at' do
      res = described_class.apply_sort(base_relation, sort: 'current_sign_in_at', direction: 'desc')
      order_sql = res.calls.first[1].first.to_s
      expect(order_sql).to include('CASE WHEN COALESCE(users.current_sign_in_at, users.last_sign_in_at) IS NULL THEN 1 ELSE 0 END ASC')
      expect(order_sql).to include('DESC')
    end
  end

  describe '.summary_counts' do
    it 'computes all 5 summary counters in a single aggregate pick query' do
      counts = described_class.summary_counts(base_relation)
      expect(counts).to eq(total: 10, admins: 2, active: 8, inactive: 2, locked: 1)
      expect(base_relation.calls.size).to eq(1)
      expect(base_relation.calls.first[0]).to eq(:pick)
      expect(base_relation.calls.first[1].size).to eq(5)
    end
  end

  describe '.active_filters?' do
    it 'returns false when no filter params are present and true otherwise' do
      expect(described_class.active_filters?({})).to be(false)
      expect(described_class.active_filters?(search: '   ', role_filter: '')).to be(false)
      expect(described_class.active_filters?(role_filter: 'admin')).to be(true)
      expect(described_class.active_filters?(site_id: '10')).to be(true)
    end
  end

  describe '.can_toggle?' do
    let(:superadmin) { Struct.new(:id).new(1) }
    let(:other_user) { Struct.new(:id).new(2) }

    it 'blocks a superadmin from toggling their own is_admin flag' do
      expect(described_class.can_toggle?(target_user: superadmin, current_user: superadmin, field: 'is_admin')).to be(false)
    end

    it 'allows toggling is_admin on another user and confirmed_at on any user' do
      expect(described_class.can_toggle?(target_user: other_user, current_user: superadmin, field: 'is_admin')).to be(true)
      expect(described_class.can_toggle?(target_user: other_user, current_user: superadmin, field: 'confirmed_at')).to be(true)
    end

    it 'rejects non-whitelisted fields' do
      expect(described_class.can_toggle?(target_user: other_user, current_user: superadmin, field: 'encrypted_password')).to be(false)
    end
  end
end
