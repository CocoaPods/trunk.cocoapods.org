require 'rack/ssl'
require 'sinatra/base'

require 'config/init'
require 'app/read_only'

module Pod
  module TrunkApp
    # Our custom request logger for development purposes.
    class RequestLogger < Rack::CommonLogger
      class AppendLogger
        def initialize(logger, message)
          @logger = logger
          @message = message
        end

        def write(msg)
          @logger.write(msg)
          @logger.write(@message)
        end
      end

      # Temporarily inject a proxy logger that we append our message to.
      def log(env, status, header, began_at)
        logger_before = env['rack.errors']
        params = env['rack.request.query_hash']
        env['rack.errors'] = AppendLogger.new(logger_before, "#{params.inspect}\n")
        super(env, status, header, began_at)
      ensure
        env['rack.errors'] = logger_before
      end
    end

    # First define the base controller class.
    class AppController < Sinatra::Base
      configure do
        set :root, ROOT
        # Nothing is served from disk.
        set :static, false
      end

      configure :production do
        enable :logging
      end

      configure :development do
        use RequestLogger
      end
    end
  end
end

# Now load subclass controllers.
require 'app/controllers/api/pods_controller'
require 'app/controllers/api/owners_controller'
require 'app/controllers/letsencrypt_controller'
require 'app/controllers/root_controller'

# Heroku's router sets X-Forwarded-For and X-Forwarded-Proto, so a Forwarded
# header comes from the client. Ignore it, or anyone could pick the IP address
# that rate limiting sees.
Rack::Request.forwarded_priority = [:x_forwarded]

# And assemble the app.
module Pod
  module TrunkApp
    App = Rack::Builder.app do
      unless ENV['RACK_ENV'] == 'development'
        # Otherwise the redirect goes to whichever host X-Forwarded-Host names.
        use Rack::SSL, :host => (ENV['RACK_ENV'] == 'production' ? 'trunk.cocoapods.org' : nil)
      end
      use ReadOnly

      run Rack::URLMap.new(
        '/api/v1/pods' => PodsController,
        '/api/v1/owners' => OwnersController,
        # Sessions only existed to authorize changes, so `pod trunk register`
        # and `pod trunk me` get the read-only explanation too.
        '/api/v1/sessions' => ->(_env) { ReadOnly.refusal },
        '/.well-known' => LetsEncryptController,
        '/' => RootController,
      )
    end
  end
end
