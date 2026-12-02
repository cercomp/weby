require 'rails_helper'

RSpec.describe AuthSource, type: :model do
  it { expect(subject).to belong_to(:user) }

  describe 'validations' do
    it 'validates uniqueness of source_type scoped to user_id' do
      user = create(:user)
      create(:user)
      AuthSource.create!(user: user, source_type: 'ldap', source_login: 'u1')

      duplicate = AuthSource.new(user: user, source_type: 'ldap', source_login: 'u2')
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:source_type]).not_to be_empty

      different_type = AuthSource.new(user: user, source_type: 'shibboleth', source_login: 'u1')
      expect(different_type).to be_valid
    end
  end

  describe '.ldap' do
    it 'returns only auth sources with ldap source_type' do
      user = create(:user)
      ldap_source = AuthSource.create!(user: user, source_type: 'ldap', source_login: 'u_ldap')
      shib_source = AuthSource.create!(user: user, source_type: 'shibboleth', source_login: 'u_shib')

      expect(AuthSource.ldap).to include(ldap_source)
      expect(AuthSource.ldap).not_to include(shib_source)
    end
  end
end
