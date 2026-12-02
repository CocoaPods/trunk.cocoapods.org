require File.expand_path('../../spec_helper', __dir__)
require 'app/controllers/api/pods_controller'

module Pod::TrunkApp
  describe PodsController, 'concerning pods and versions' do
    extend SpecHelpers::Response
    extend SpecHelpers::Fixtures

    before do
      @owner = create_owner
      @pod = create_pod('AFNetworking', @owner)
      @version = @pod.add_version(:name => '1.2.0')
    end

    it "returns a 404 when a pod or version can't be found" do
      get '/FANetworking/versions/1.2.0'
      last_response.status.should == 404
      get '/AFNetworking/versions/0.2.1'
      last_response.status.should == 404
    end

    it 'considers a pod nonexistent if no version is published yet' do
      get '/AFNetworking'
      last_response.status.should == 404
      last_response.body.should == { 'error' => 'No pod found with the specified name.' }.to_json
    end

    it 'returns an overview of a pod including only the published versions' do
      @pod.add_version(:name => '0.2.1')
      publish(@version, @owner)
      get '/AFNetworking'
      last_response.status.should == 200
      last_response.body.should == {
        'versions' => [@version.public_attributes],
        'owners' => [@owner.public_attributes],
      }.to_json
    end

    it 'lists only the published versions, oldest first' do
      newer = @pod.add_version(:name => '2.0.0')
      deleted = @pod.add_version(:name => '1.9.0', :deleted => true)
      publish(newer, @owner)
      publish(@version, @owner)
      publish(deleted, @owner)
      @pod.add_version(:name => '3.0.0')
      get '/AFNetworking'
      json_response['versions'].map { |version| version['name'] }.should == ['1.2.0', '2.0.0']
    end

    it "considers a pod version nonexistent if it's not yet published" do
      get '/AFNetworking/versions/1.2.0'
      last_response.status.should == 404
      last_response.body.should == { 'error' => 'No pod found with the specified version.' }.to_json
    end

    it 'returns an overview of a published pod version' do
      publish(@version, @owner)
      @version.add_log_message(:level => 'info', :message => 'Pushed.')
      get '/AFNetworking/versions/1.2.0'
      last_response.status.should == 200
      last_response.body.should == {
        'messages' => @version.log_messages.map(&:public_attributes),
        'data_url' => @version.data_url,
      }.to_json
      json_response['messages'].size.should == 1
    end

    it "considers a pod and its versions nonexistent if it's marked as being deleted" do
      publish(@version, @owner)
      @pod.update(:deleted => true)
      get '/AFNetworking'
      last_response.status.should == 404
      last_response.body.should == { 'error' => 'No pod found with the specified name.' }.to_json
      get '/AFNetworking/versions/1.2.0'
      last_response.status.should == 404
      last_response.body.should == { 'error' => 'No pod found with the specified version.' }.to_json
    end

    it "considers a version nonexistent if it's marked as being deleted" do
      publish(@version, @owner)
      @version.update(:deleted => true)
      get '/AFNetworking/versions/1.2.0'
      last_response.status.should == 404
    end

    it 'ignores the authentication token `pod trunk info` sends along' do
      publish(@version, @owner)
      get '/AFNetworking', nil, 'HTTP_AUTHORIZATION' => 'Token 34jk45df98'
      last_response.status.should == 200
    end
  end

  describe PodsController, 'concerning specs' do
    extend SpecHelpers::Fixtures

    before do
      @owner = create_owner
      @pod = create_pod('AFNetworking', @owner)
      publish(@pod.add_version(:name => '0.2.1'), @owner)
      publish(@pod.add_version(:name => '1.2.0-beta1'), @owner)
      @pod.add_version(:name => '6.2.1')
      publish(@pod.add_version(:name => '1.2.0'), @owner)
    end

    it "returns a 404 when a pod or version can't be found" do
      get '/FANetworking/specs/1.2.0'
      last_response.status.should == 404
      get '/FANetworking/specs/latest'
      last_response.status.should == 404
      get '/AFNetworking/specs/6.2.1'
      last_response.status.should == 404
    end

    it 'redirects to GitHub when a version is found' do
      get '/AFNetworking/specs/latest'
      last_response.should.be.redirect?
      last_response.headers['Location'].should == 'https://raw.githubusercontent.com/' \
                                                  'CocoaPods/Specs/3ca23060197547eef92983f15590b5a87270615f/Specs/AFNetworking/1.2.0/AFNetworking.podspec.json'

      get '/AFNetworking/specs/1.2.0'
      last_response.should.be.redirect?
      last_response.headers['Location'].should == 'https://raw.githubusercontent.com/' \
                                                  'CocoaPods/Specs/3ca23060197547eef92983f15590b5a87270615f/Specs/AFNetworking/1.2.0/AFNetworking.podspec.json'
    end

    it 'skips deleted versions when looking for the latest spec' do
      PodVersion.where(:name => '1.2.0').update(:deleted => true)
      get '/AFNetworking/specs/latest'
      last_response.headers['Location'].should.end_with '/Specs/AFNetworking/1.2.0-beta1/AFNetworking.podspec.json'
    end

    it 'redirects to GitHub when a post-shard version is found' do
      PodVersion::SOURCE_METADATA.stubs(:prefix_lengths).returns([1, 1, 1])
      Commit.dataset.update(:created_at => DateTime.now)
      get '/AFNetworking/specs/latest'
      last_response.should.be.redirect?
      last_response.headers['Location'].should == 'https://raw.githubusercontent.com/' \
                                                  'CocoaPods/Specs/3ca23060197547eef92983f15590b5a87270615f/Specs/a/7/5/AFNetworking/1.2.0/AFNetworking.podspec.json'

      get '/AFNetworking/specs/1.2.0'
      last_response.should.be.redirect?
      last_response.headers['Location'].should == 'https://raw.githubusercontent.com/' \
                                                  'CocoaPods/Specs/3ca23060197547eef92983f15590b5a87270615f/Specs/a/7/5/AFNetworking/1.2.0/AFNetworking.podspec.json'
    end

    it 'redirects to GitHub when a pre-shard version is found' do
      PodVersion::SOURCE_METADATA.stubs(:prefix_lengths).returns([1, 1, 1])
      Commit.dataset.update(:created_at => DateTime.new(1900))
      get '/AFNetworking/specs/latest'
      last_response.should.be.redirect?
      last_response.headers['Location'].should == 'https://raw.githubusercontent.com/' \
                                                  'CocoaPods/Specs/3ca23060197547eef92983f15590b5a87270615f/Specs/AFNetworking/1.2.0/AFNetworking.podspec.json'

      get '/AFNetworking/specs/1.2.0'
      last_response.should.be.redirect?
      last_response.headers['Location'].should == 'https://raw.githubusercontent.com/' \
                                                  'CocoaPods/Specs/3ca23060197547eef92983f15590b5a87270615f/Specs/AFNetworking/1.2.0/AFNetworking.podspec.json'
    end
  end
end
