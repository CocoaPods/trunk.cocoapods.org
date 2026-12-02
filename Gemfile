source 'https://rubygems.org'
ruby File.read(File.join(File.dirname(__FILE__), '.ruby-version')).chomp

gem 'cocoapods-core', '~> 1.11'
gem 'dalli', '~> 3.2.8'
gem 'json'
gem 'newrelic_rpm'
gem 'pg', '~> 1.5'
gem 'rack-attack', '~> 6.7.0'

gem 'rack-ssl'
gem 'sequel', '~> 5.86'

gem 'sinatra', '~> 4.1'

group :rake do
  gem 'rake'
  gem 'terminal-table'
end

group :development, :production do
  gem 'puma'
end

group :development do
  gem 'foreman'
  gem 'kicker'
  gem 'saga'

  gem 'pry'

  gem 'sinatra-contrib'
end

group :test do
  gem 'bacon'
  gem 'mocha-on-bacon'
  gem 'prettybacon'
  gem 'rack-test'
  gem 'rubocop'
  gem 'rubocop-performance'
  gem 'rubocop-rake', '~> 0.6.0'
  gem 'rubocop-sequel', '~> 0.3.7'
end
