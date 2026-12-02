require 'app/models/owner'
require 'app/models/pod_version'

module Pod
  module TrunkApp
    class Pod < Sequel::Model
      self.dataset = :pods

      plugin :timestamps

      one_to_many :versions, :class => 'Pod::TrunkApp::PodVersion'
      many_to_many :owners

      alias deleted? deleted

      # Finds a pod by name that has *not* been deleted.
      #
      def self.find_by_name(name)
        first(:deleted => false, :name => name)
      end

      def public_attributes
        {
          'name' => name,
          'created_at' => created_at,
          'updated_at' => updated_at,
        }
      end
    end
  end
end
