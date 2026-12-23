Weby::Rights.seed_roles

admin = User.find_or_initialize_by(login: 'admin')
if admin.new_record?
  admin.assign_attributes(
    password: 'Admin1',
    password_confirmation: 'Admin1',
    email: 'admin@domain.com',
    first_name: 'Administrador',
    last_name: 'do Sistema',
    is_admin: true
  )
  admin.skip_confirmation!
  admin.save!
end

[
  ['pt-BR', 'Brazil.png'],
  ['en',    'United States of America(USA).png'],
  ['es',    'Spain.png'],
  ['fr',    'France.png'],
  ['zh-CN', 'China.png'],
  ['it',    'Italy.png'],
  ['de',    'Germany.png']
].each do |name, flag|
  Locale.find_or_create_by!(name: name) do |locale|
    locale.flag = flag
  end
end

# Site completo de demonstração (tema Horizonte + todas as funcionalidades)
load Rails.root.join('db/seeds/example_site.rb')
