# Fills a development database with a few pods to read back through the API:
#
#   $ rake db:seed
#
require 'securerandom'
require 'uri'

$LOAD_PATH.unshift(File.expand_path('..', __dir__))
ENV['RACK_ENV'] ||= 'development'

database_host = URI(ENV.fetch('DATABASE_URL', 'postgres://localhost')).host.to_s
if ENV['RACK_ENV'] == 'production' || !['', 'localhost', '127.0.0.1', '[::1]'].include?(database_host)
  abort '[!] Refusing to seed anything but a local, non-production database.'
end

# The app's database connections refuse writes unless told otherwise.
ENV['TRUNK_DB_ALLOW_WRITES'] = 'true'
require 'config/init'
require 'app/models/pod'

module Pod
  module TrunkApp
    def self.seed_pod(name, owners, version_names)
      pod = Pod.create(:name => name)
      owners.each { |owner| pod.add_owner(owner) }
      version_names.each do |version_name|
        version = pod.add_version(:name => version_name)
        specification = { 'name' => name, 'version' => version_name }
        version.add_commit(:committer => owners.first, :sha => SecureRandom.hex(20),
                           :specification_data => JSON.pretty_generate(specification))
        version.add_log_message(:level => 'info', :owner => owners.first,
                                :message => "Push for `#{name} #{version_name}' has been pushed.")
      end
      pod
    end

    DB.transaction do
      orta = Owner.create(:email => 'orta@example.com', :name => 'Orta')
      artsy = Owner.create(:email => 'artsy@example.com', :name => 'Artsy')
      mattt = Owner.create(:email => 'mattt@example.com', :name => 'Mattt Thompson')
      kyle = Owner.create(:email => 'kyle@example.com', :name => 'Kyle Fuller')

      seed_pod('ARAnalytics', [orta, artsy], %w[2.0.0 2.1.0 2.2.0])
      seed_pod('AFNetworking', [mattt], %w[1.3.4 2.0.0 2.0.1])
      seed_pod('AFIncrementalStore', [mattt], %w[0.5.1]).update(:deleted => true)
      seed_pod('KFData', [kyle], %w[0.9.0 1.0.0])
    end

    puts '[!] Seeded ARAnalytics, AFNetworking, AFIncrementalStore (deleted) and KFData.'
  end
end
