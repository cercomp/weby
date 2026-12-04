source 'https://rubygems.org'

ruby '3.3.14'

gem 'rails', '8.1.4.1'
gem 'rake', '13.0.1'

gem 'thin', '~> 1.7.2'
gem 'puma', '~> 8.0', '>= 8.0.2'
gem 'pg', '~> 1.5'

# Cache and Redis
gem 'redis', '~> 4.2'
gem 'hiredis', '~> 0.6.3'
gem 'connection_pool', '~> 2.4'
gem 'sidekiq', '~> 7.3'

gem 'bootsnap', '~> 1.18', require: false

# js and css frameworks
gem 'jquery-rails', '~> 4.6'
gem 'jquery-ui-rails', '~> 8.0'
gem 'bootstrap-sass', '~> 3.4.1'
gem 'cropper-rails', '~> 2.3.2.1'
gem 'font-awesome-rails', '~> 4.7.0.5'
gem 'fullcalendar-rails'

#storage
gem 'aws-sdk-s3', '~> 1.208'
gem 'fog-aws'
gem 'asset_sync'

#elastic
gem 'searchkick', '~> 4.3.0'
gem 'elasticsearch', '~> 7.6.0'
gem 'oj' #boost json parsing

# Ominiauth
gem 'omniauth-shibboleth'

# assets
gem 'sprockets', '3.7.2'
gem 'sprockets-rails', '3.4.2'
gem 'sassc-rails', '2.1.2'
gem 'terser', '~> 1.1.12'
gem 'tilt', '~> 2.6'
#gem 'therubyracer', platforms: :ruby
gem 'non-stupid-digest-assets', '~> 1.0.11' # Generate assets without digest.

gem 'simple_form', '~> 5.0.2'
gem 'rails-observers', '~> 0.1.5'
gem 'devise', '~> 5.0'
gem 'kaminari', '~> 1.2.0'
gem 'paperclip', :git => 'https://github.com/leo-souza/paperclip.git'
gem 'acts-as-taggable-on', '~> 13.0'
gem 'gretel', '~> 3.0.9'
gem 'clipboard-rails', '~> 1.7.1'
gem 'zip-zip', '~> 0.3'
gem "nori"
gem 'simple_captcha2', require: 'simple_captcha'
gem 'active_model_serializers'
gem 'activemodel-serializers-xml'

gem 'useragent', '~> 0.16'

gem 'net-ldap', '~> 0.16.0'
gem 'prawn', '~> 2.0.1'
gem 'prawn-table', '~> 0.2.1'
gem 'momentjs-rails', '~> 2.20.1'
gem 'bootstrap-daterangepicker-rails', '~> 3.0.4'
gem 'redcarpet', '~> 3.5.1'

# error tracking
gem 'rollbar'

gem 'rails-html-sanitizer', '~> 1.6'
gem 'psych', '~> 3.3.4'
gem 'json', '~> 2.0'

#rswag
gem 'rswag'
gem 'rswag-specs'

# rails assets org (vendored locally in vendor/gems because rails-assets.org is offline/deprecated)
gem 'rails-assets-jquery', '3.6.3', path: 'vendor/gems/rails-assets-jquery-3.6.3'
gem 'rails-assets-select2', '3.5.4', path: 'vendor/gems/rails-assets-select2-3.5.4'
gem 'rails-assets-tinymce', '4.8.5', path: 'vendor/gems/rails-assets-tinymce-4.8.5'

group :development, :test do
  gem 'rspec-rails', '~> 8.0'
  gem 'pry-rails'
  gem 'pry-byebug'
  gem 'dotenv-rails', '~>2.7.5'
end

group :development do
  gem 'binding_of_caller', '~> 1.0'
  gem 'better_errors', '~> 2.10'
  gem 'letter_opener', '~> 1.10'
  gem 'bullet'
end

group :test do
  gem 'rails-controller-testing'
  gem 'shoulda-matchers', '~> 6.5'
  gem 'factory_bot_rails', '~> 6.5'
  gem 'selenium-webdriver', '~> 4.0'
  gem 'capybara'
end

#Extensions gems
Dir.glob(File.join('vendor', 'engines', '*')) do |file|
  gem file.split('/')[-1], :path => file
end
eval(File.read('Gemfile-ext')) if File.exist?('Gemfile-ext')
