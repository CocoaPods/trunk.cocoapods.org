require File.expand_path('../spec_helper', __dir__)
require 'app/controllers/api_controller'

module Pod::TrunkApp
  class APIController
    def raise_test_error; end

    get '/raise_test_error' do
      raise_test_error
    end
  end

  describe APIController, 'concerning error handling' do
    extend SpecHelpers::Response

    before do
      APIController.any_instance.stubs(:catch_unexpected_errors?).returns(true)
    end

    it 'catches all unexpected errors without leaking them' do
      APIController.any_instance.stubs(:raise_test_error).raises(StandardError, 'secret details')
      get '/raise_test_error'
      last_response.status.should == 500
      json_response['error'].should.match /An internal server error occurred/
      last_response.body.should.not.include 'secret details'
    end

    it 'reports all unexpected errors' do
      error = StandardError.new('oops')
      APIController.any_instance.stubs(:raise_test_error).raises(error)
      NewRelic::Agent.expects(:notice_error).at_least(0)
      NewRelic::Agent.expects(:notice_error).with(error, { :uri => '/raise_test_error' })
      get '/raise_test_error', { 'key' => 'value' }, 'HTTP_REFERER' => 'http://example.com'
    end
  end
end
