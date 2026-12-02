# -- General ------------------------------------------------------------------

ROOT = File.expand_path('..', __dir__)

ENV['RACK_ENV'] ||= 'production'
ENV['DATABASE_URL'] ||= "postgres://localhost/trunk_cocoapods_org_#{ENV['RACK_ENV']}"
ENV['GH_REPO'] ||= 'CocoaPods/Specs'

require 'sinatra/base'
if ENV['RACK_ENV'] == 'development'
  require 'sinatra/reloader'
end

require 'i18n'
I18n.enforce_available_locales = false
require 'active_support/core_ext/numeric/time'
require 'active_support/core_ext/date/calculations'

require 'active_support/core_ext/time/zones'
require 'active_support/core_ext/time/calculations'
Time.zone = 'UTC'

# Explicitly load the C-ext version.
require 'json/ext'

require 'cocoapods-core'

if !defined?(IRB) && ENV['RACK_ENV'] == 'production'
  require 'newrelic_rpm'
end

# -- Logging ------------------------------------------------------------------

require 'logger'
require 'fileutils'

if ENV['TRUNK_APP_LOG_TO_STDOUT']
  STDOUT.sync = true
  STDERR.sync = true
  TRUNK_APP_LOGGER = Logger.new(STDOUT)
  TRUNK_APP_LOGGER.level = Logger::INFO
else
  FileUtils.mkdir_p(File.join(ROOT, 'log'))
  TRUNK_APP_LOG_FILE = File.new(File.join(ROOT, "log/#{ENV['RACK_ENV']}.log"), 'a+')
  TRUNK_APP_LOG_FILE.sync = true
  TRUNK_APP_LOGGER = Logger.new(TRUNK_APP_LOG_FILE)
  TRUNK_APP_LOGGER.level = Logger::DEBUG
end

# -- Database -----------------------------------------------------------------

require 'sequel'
require 'pg'

db_options = { :loggers => [] }
db_options[:loggers] << TRUNK_APP_LOGGER unless ENV['RACK_ENV'] == 'production'

# Trunk is read-only, so its database connections are too: each one starts by
# telling Postgres to refuse writes, so an INSERT, UPDATE or DELETE that finds
# its way back into the code fails instead of landing. The test suite, the
# seeds and one-off console sessions opt out with TRUNK_DB_ALLOW_WRITES=true.
# Queries also get cut off well before Heroku's router gives up on a request.
unless ENV['TRUNK_DB_ALLOW_WRITES'] == 'true'
  db_options[:connect_sqls] = [
    'SET SESSION CHARACTERISTICS AS TRANSACTION READ ONLY',
    "SET statement_timeout = '15s'",
  ]
end

DB = Sequel.connect(ENV['DATABASE_URL'], db_options)
DB.timezone = :utc

# -- Console ------------------------------------------------------------------

if defined?(IRB)
  puts "[!] Loading `#{ENV['RACK_ENV']}' environment."
  Dir.chdir(ROOT) do
    Dir.glob('app/models/*.rb').each do |model|
      require model[0..-4]
    end
  end
  include Pod::TrunkApp
end
