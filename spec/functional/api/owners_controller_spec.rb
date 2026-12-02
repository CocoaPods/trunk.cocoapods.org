require File.expand_path('../../spec_helper', __dir__)
require 'app/controllers/api/owners_controller'

module Pod::TrunkApp
  describe OwnersController, 'concerning the details of a single owner' do
    extend SpecHelpers::Response
    extend SpecHelpers::Fixtures

    it 'shows an owners public attributes' do
      owner = create_owner
      pod1 = create_pod('Test1', owner)
      pod2 = create_pod('Test2', owner)

      get "/#{owner.email}"
      last_response.status.should == 200

      attributes = owner.public_attributes
      attributes['pods'] = [pod1.public_attributes, pod2.public_attributes]
      json_response.should == JSON.parse(attributes.to_json)
    end

    it 'finds an owner regardless of the case of the email address' do
      owner = create_owner
      get "/#{owner.email.upcase}"
      last_response.status.should == 200
    end

    it '404s if no such owner is found' do
      get '/not-even-a-valid-email'
      last_response.status.should == 404
    end
  end
end
