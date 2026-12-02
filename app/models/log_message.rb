require 'app/models/owner'

module Pod
  module TrunkApp
    class LogMessage < Sequel::Model
      self.dataset = :log_messages

      plugin :timestamps

      many_to_one :owner
      many_to_one :pod_version

      def public_attributes
        { created_at => message }
      end

      def level
        value = super
        value.to_sym if value
      end
    end
  end
end
