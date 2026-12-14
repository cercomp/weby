require Rails.root.join('app/models/application_record')

require 'weby/content_i18n'
require 'weby/multisites'
require 'weby/form/show_errors'
require 'weby/components'
require 'weby/routing'
require 'weby/rights'
require 'weby/settings'
require 'weby/theme'
require 'weby/themes'
require 'weby/bots'
require 'weby/assets'
require './db/data_migrations/theme_migration'

# Adds the components and theme views to the applications views path
ActionController::Base.view_paths +=
  Dir[Rails.root.join('**', 'lib', '**', 'weby', '**', 'components')]
ActionController::Base.view_paths +=
    Dir[Rails.root.join('lib', 'weby', 'themes', '*')]

Rails.application.config.assets.paths +=
  Dir[Rails.root.join('**', 'weby', '**', 'components', '**', 'assets', '*')]
Rails.application.config.assets.paths +=
    Dir[Rails.root.join('lib', 'weby', 'themes', '*', 'assets', '*')]

# Initialize the components
Dir.glob(File.join('**', 'weby', '**', 'components', '*', 'init.rb')) do |rb_file|
  load rb_file
end

# Initialize the extensions
Dir.glob(File.join('vendor', 'engines', '*', 'init.rb')) do |rb_file|
  load rb_file
end
# extensions from core
Dir.children(Rails.root.join('lib', 'weby', 'extensions')).sort.each do |file|
  next unless file.end_with?('.rb')
  ext_name = file.sub(/\.rb\z/, '')
  require "weby/extensions/#{ext_name}"
  ext_mod = Object.const_get(ext_name.camelize)
  ext_settings = ext_mod.const_defined?(:SETTINGS) ? ext_mod::SETTINGS : [:from_core]
  ::Weby::register_extension(
    Weby::Extension.new(
      ext_name.to_sym,
      author: 'Cercomp - Equipe Web',
      menu_position: ext_mod::POSITION,
      settings: ext_settings
    )
  )
end


Weby::Bots.load_list
