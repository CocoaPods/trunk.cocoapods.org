require 'app/controllers/api_controller'
require 'app/models/pod'

module Pod
  module TrunkApp
    class PodsController < APIController
      get '/:name' do
        if pod = Pod.find_by_name(params[:name])
          versions = pod.versions_dataset.published.order(:id).all
          unless versions.empty?
            json_message(200, 'versions' => versions.map(&:public_attributes),
                              'owners' => pod.owners.map(&:public_attributes))
          end
        end
        json_error(404, 'No pod found with the specified name.')
      end

      get '/:name/versions/:version' do
        if (pod = Pod.find_by_name(params[:name])) && (version = pod.versions_dataset.where(:name => params[:version]).first) && version.published?
          json_message(200, 'messages' => version.log_messages.map(&:public_attributes),
                            'data_url' => version.data_url)
        end
        json_error(404, 'No pod found with the specified version.')
      end

      get '/:name/specs/latest' do
        commits = DB[<<-SQL, params[:name]].all
          SELECT DISTINCT ON (pod_versions.id)
              pods.name          "name",
              pod_versions.name  "version",
              commits.sha        "sha",
              commits.created_at "created_at"
          FROM
              pods
          LEFT JOIN
              pod_versions ON pods.id = pod_versions.pod_id
          INNER JOIN
              commits      ON pod_versions.id = commits.pod_version_id
          WHERE
              pods.name = ? AND pods.deleted is false AND pod_versions.deleted is false
          ORDER BY
              pod_versions.id
        SQL
        if commit = commits.max_by { |c| Version.new(c[:version]) }
          path = PodVersion.destination_path(commit[:name], commit[:version], commit[:created_at])
          # No ETag: on Ruby < 3.2, Sinatra's If-None-Match parsing takes
          # seconds of CPU on a long crafted header.
          cache_control :public, :must_revalidate, :max_age => 60
          last_modified commit[:created_at]

          redirect format(PodVersion::DATA_URL, commit[:sha], path)
        end
        json_error(404, 'No pod found with the specified name.')
      end

      get '/:name/specs/:version' do
        if (pod = Pod.find_by_name(params[:name])) && (version = pod.versions_dataset.where(:name => params[:version]).first) && version.published?
          redirect version.data_url
        end
        json_error(404, 'No pod found with the specified name and version.')
      end
    end
  end
end
