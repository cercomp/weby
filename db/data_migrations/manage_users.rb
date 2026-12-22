# Migrate permissions for manage roles

Role.find_each do |role|
  perm = Weby::SafeHashSerializer.parse(role.permissions)
  next unless perm.is_a?(Hash)

  if perm['users'].to_a.include?('change_roles')
    perm['users'] << 'manage_roles' unless perm['users'].include?('manage_roles')
  end

  role.update(permissions: Weby::SafeHashSerializer.dump(perm))
end
