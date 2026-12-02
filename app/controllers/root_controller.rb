require 'app/controllers/app_controller'

module Pod
  module TrunkApp
    class RootController < AppController
      get '/' do
        redirect 'https://blog.cocoapods.org/CocoaPods-Specs-Repo/'
      end
    end
  end
end
