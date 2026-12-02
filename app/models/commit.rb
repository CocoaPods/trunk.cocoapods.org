require 'app/models/owner'

module Pod
  module TrunkApp
    class Commit < Sequel::Model
      self.dataset = :commits

      plugin :timestamps

      many_to_one :committer, :class => 'Pod::TrunkApp::Owner'
      many_to_one :pod_version
    end
  end
end
