require 'json'
require 'rack'
require 'stringio'

module Pod
  module TrunkApp
    # CocoaPods Trunk became read-only on December 2nd 2026, see
    # https://blog.cocoapods.org/CocoaPods-Specs-Repo/.
    #
    # This wraps the whole app. Anything other than a GET or HEAD is refused
    # here, before it reaches a controller, so no write route is reachable even
    # if one gets added back by mistake. It also adds headers that suit an app
    # which only serves JSON, plain text and redirects.
    #
    class ReadOnly
      MESSAGE = 'CocoaPods Trunk became read-only on December 2nd 2026 and no longer ' \
                "accepts new Podspecs or changes to pods, owners or sessions.\n\n" \
                'Existing pods and builds are not affected, everything already on Trunk ' \
                "stays available. For new releases, Swift Package Manager is the way forward.\n\n" \
                "- Read-only plan: https://blog.cocoapods.org/CocoaPods-Specs-Repo/\n" \
                "- Support plans: https://blog.cocoapods.org/CocoaPods-Support-Plans/\n\n" \
                'If you need to ship a critical security fix to an existing pod, email ' \
                'info@cocoapods.org with the pod name.'.freeze

      ALLOWED_METHODS = %w[GET HEAD].freeze

      SECURITY_HEADERS = {
        'content-security-policy' => "default-src 'none'; frame-ancestors 'none'",
        'referrer-policy' => 'no-referrer',
        'x-content-type-options' => 'nosniff',
        'x-frame-options' => 'DENY',
      }.freeze

      REFUSAL_BODY = { 'error' => MESSAGE }.to_json.freeze

      # The response for anything Trunk no longer does. `pod trunk` prints the
      # `error` value, and a 403 tells clients there is no point retrying.
      #
      def self.refusal
        [403, { 'content-type' => 'application/json' }, [REFUSAL_BODY]]
      end

      def initialize(app)
        @app = app
      end

      def call(env)
        status, headers, body =
          if ALLOWED_METHODS.include?(env[Rack::REQUEST_METHOD])
            @app.call(without_body(env))
          else
            self.class.refusal
          end
        [status, Rack::Headers[headers].merge!(SECURITY_HEADERS), body]
      end

      private

      # Nothing Trunk serves reads a request body, so hide any that comes with
      # a GET, otherwise Rack would still parse form and multipart bodies (and
      # write multipart files to disk) when Sinatra collects the params.
      #
      def without_body(env)
        env.delete('CONTENT_TYPE')
        env.delete('CONTENT_LENGTH')
        env[Rack::RACK_INPUT] = StringIO.new(String.new(:encoding => Encoding::BINARY))
        env
      end
    end
  end
end
