require 'app/models/commit'
require 'app/models/log_message'

require 'yaml'

module Pod
  module TrunkApp
    class PodVersion < Sequel::Model
      DATA_URL = "https://raw.githubusercontent.com/#{ENV['GH_REPO']}/%s/%s"

      SOURCE_METADATA = Source::Metadata.new YAML.load(ENV.fetch('MASTER_SOURCE_METADATA') { '{}' })
      PRE_SHARD_SOURCE_METADATA = Source::Metadata.new({})
      SHARD_TIME = DateTime.new(2016, 11, 11, 3, 8, 0, '-6')

      self.dataset = :pod_versions

      plugin :timestamps

      many_to_one :pod
      one_to_many :log_messages, :order => Sequel.asc(:created_at)
      one_to_many :commits, :order => Sequel.asc(:created_at)

      alias deleted? deleted

      dataset_module do
        # The versions `published?` is true for, found in one query that
        # doesn't load the commits and their specification data.
        def published
          has_commits = Commit.where(:pod_version_id => Sequel[:pod_versions][:id]).select(1).exists
          where(Sequel.~(:deleted => true)).where(has_commits)
        end
      end

      def published?
        !deleted? && commits.any?
      end

      def last_published_by
        commits.last
      end

      def commit_sha
        last_published_by.sha
      end

      def public_attributes
        { 'name' => name, 'created_at' => created_at }
      end

      def destination_path
        self.class.destination_path(pod.name, name, last_published_by&.created_at)
      end

      def self.destination_path(name, version, created_at = nil)
        File.join('Specs',
                  metadata(created_at).path_fragment(name, version),
                  "#{name}.podspec.json")
      end

      def self.metadata(created_at)
        if created_at.nil? || created_at > SHARD_TIME
          SOURCE_METADATA
        else
          PRE_SHARD_SOURCE_METADATA
        end
      end
      private_class_method :metadata

      def data_url
        format(DATA_URL, commit_sha, destination_path) if commit_sha
      end
    end
  end
end
