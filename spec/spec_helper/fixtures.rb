module SpecHelpers
  # Builds the records Trunk serves. The app itself never writes them, the
  # specs can because they run with TRUNK_DB_ALLOW_WRITES.
  #
  module Fixtures
    COMMIT_SHA = '3ca23060197547eef92983f15590b5a87270615f'.freeze

    def create_owner(email = 'appie@example.com', name = 'Appie Duran')
      Pod::TrunkApp::Owner.create(:email => email, :name => name)
    end

    def create_pod(name, owner = nil)
      pod = Pod::TrunkApp::Pod.create(:name => name)
      pod.add_owner(owner) if owner
      pod
    end

    def publish(version, committer, sha = COMMIT_SHA)
      version.add_commit(:committer => committer, :sha => sha, :specification_data => 'DATA')
    end
  end
end
