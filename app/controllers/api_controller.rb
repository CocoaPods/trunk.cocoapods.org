require 'app/controllers/app_controller'

require 'newrelic_rpm'

module Pod
  module TrunkApp
    class APIController < AppController
      private

      # --- Request / Response --------------------------------------------------------------------

      before do
        content_type(:json)

        # Pod names, versions and emails from the path go into queries, and
        # neither Ruby nor Postgres can work with invalid UTF-8 or NUL bytes.
        path = Rack::Utils.unescape_path(request.path_info).dup.force_encoding(Encoding::UTF_8)
        unless path.valid_encoding? && !path.include?("\0")
          json_error(400, 'The request path is not valid UTF-8.')
        end
      end

      def json_error(status, message)
        error(status, { 'error' => message }.to_json)
      end

      def json_message(status, content)
        halt(status, content.to_json)
      end

      # --- Errors --------------------------------------------------------------------------------

      configure :development do
        # Otherwise our handlers below aren't used in development mode.
        set :show_exceptions, :after_handler
      end

      def catch_unexpected_errors?
        settings.environment != :test
      end

      error 500 do |*args|
        # Unless a specific HTTP 500 response was thrown, this is a bubbled-up exception.
        if error = args.first
          if catch_unexpected_errors?
            NewRelic::Agent.notice_error(error, { :uri => request.path })
            throw_internal_server_error!
          else
            raise error
          end
        end
      end

      def throw_internal_server_error!
        json_error(500, 'An internal server error occurred. Please check for any known status ' \
                        'issues at https://twitter.com/CocoaPods and try again later.')
      end
    end
  end
end
