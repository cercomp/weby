# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Calendar::Event, type: :model do
  describe '#sync_fields' do
    it 'reads safe YAML arrays of strings' do
      event = described_class.new
      event.write_attribute(:sync_fields, "---\n- name\n- begin_at\n")
      expect(event.sync_fields).to eq(%w[name begin_at])
    end

    it 'blocks arbitrary Ruby object YAML payloads and returns an empty array' do
      event = described_class.new
      malicious_yaml = "--- !ruby/object:Gem::Installer\ni: x\n"
      event.write_attribute(:sync_fields, malicious_yaml)

      expect(event.sync_fields).to eq([])
    end

    it 'returns an empty array when YAML deserializes to a non-string array or malformed payload' do
      event = described_class.new
      event.write_attribute(:sync_fields, "---\n:key: value\n")
      expect(event.sync_fields).to eq([])

      event.write_attribute(:sync_fields, ':::invalid:::yaml:::')
      expect(event.sync_fields).to eq([])
    end
  end

  describe '#same_date?' do
    it 'returns true when end_at is nil or falls on the same date as begin_at' do
      event_single = described_class.new(begin_at: Time.zone.parse('2026-12-05 09:00'), end_at: nil)
      event_same = described_class.new(
        begin_at: Time.zone.parse('2026-12-05 09:00'),
        end_at: Time.zone.parse('2026-12-05 18:00')
      )
      event_diff = described_class.new(
        begin_at: Time.zone.parse('2026-12-05 09:00'),
        end_at: Time.zone.parse('2026-12-06 18:00')
      )

      expect(event_single.same_date?).to be(true)
      expect(event_same.same_date?).to be(true)
      expect(event_diff.same_date?).to be(false)
    end
  end

  describe '.get_events_db' do
    it 'sanitizes sort_column and sort_direction against SQL injection' do
      site = create(:site)
      relation = described_class.get_events_db(
        site,
        sort_column: '(SELECT pg_sleep(5))',
        sort_direction: 'desc; DROP TABLE users--',
        page: 1,
        per_page: 10
      )

      expect(relation.to_sql).to include('calendar_events.created_at desc')
      expect(relation.to_sql).not_to include('pg_sleep')
      expect(relation.to_sql).not_to include('DROP TABLE')
    end
  end
end
