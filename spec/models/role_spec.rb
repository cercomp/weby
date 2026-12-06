require 'rails_helper'

describe Role do
  it { expect(subject).to validate_presence_of(:name) }
  it { expect(subject).to belong_to(:site).optional }
  it { expect(subject).to have_and_belong_to_many(:users) }

  describe '#permissions_hash (DT-01)' do
    it 'reads legacy Ruby Hash strings and canonical JSON safely without eval' do
      legacy_role = Role.new(name: 'Editor', permissions: '{"pages"=>["index", "show"]}')
      expect(legacy_role.permissions_hash).to eq('pages' => %w[index show])

      json_role = Role.new(name: 'Redator', permissions: '{"pages":["index"]}')
      expect(json_role.permissions_hash).to eq('pages' => ['index'])
    end

    it 'returns an empty hash for local_admin sentinel permissions' do
      admin_role = Role.new(name: 'Admin', permissions: 'Admin')
      expect(admin_role.permissions_hash).to eq({})
    end

    it 'rejects malicious payloads without executing Ruby code' do
      malicious = Role.new(name: 'Evil', permissions: 'system("id")')
      expect { malicious.permissions_hash }.to raise_error(Weby::SafeHashSerializer::UnsafePayloadError)
    end
  end
end
