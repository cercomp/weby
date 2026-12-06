# frozen_string_literal: true

namespace :weby do
  namespace :serialization do
    desc 'Converte colunas legadas (roles.permissions, skins.variables, components.settings) para JSON canônico. Use DRY_RUN=0 para persistir.'
    task migrate_to_json: :environment do
      dry_run = ENV.fetch('DRY_RUN', '1') != '0'
      puts "[weby:serialization:migrate_to_json] mode=#{dry_run ? 'DRY_RUN' : 'APPLY'}"

      targets = [
        { label: 'Role#permissions', scope: Role.no_local_admin, column: :permissions },
        { label: 'Skin#variables', scope: Skin.all, column: :variables },
        { label: 'Component#settings', scope: Component.all, column: :settings }
      ]

      targets.each do |target|
        total = 0
        already_json = 0
        converted = 0
        errors = 0

        target[:scope].find_each(batch_size: 500) do |record|
          total += 1
          raw = record.read_attribute(target[:column])
          next if raw.blank?

          if Weby::SafeHashSerializer.json_object?(raw)
            already_json += 1
            next
          end

          begin
            parsed = Weby::SafeHashSerializer.parse(raw)
            dumped = Weby::SafeHashSerializer.dump(parsed)
            raise 'Round-trip mismatch' unless Weby::SafeHashSerializer.parse(dumped) == parsed

            record.update_column(target[:column], dumped) unless dry_run
            converted += 1
          rescue StandardError => e
            errors += 1
            warn "[#{target[:label]}] id=#{record.id} error=#{e.class}: #{e.message}"
          end
        end

        puts "[#{target[:label]}] total=#{total} already_json=#{already_json} to_convert=#{converted} errors=#{errors}"
      end
    end
  end
end
