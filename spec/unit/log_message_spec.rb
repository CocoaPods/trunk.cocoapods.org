require File.expand_path('../spec_helper', __dir__)

module Pod::TrunkApp
  describe LogMessage do
    extend SpecHelpers::Fixtures

    before do
      @version = create_pod('AFNetworking').add_version(:name => '1.2.0')
      @message = @version.add_log_message(:level => 'warning', :message => 'Push for `AFNetworking 1.2.0` has been pushed.')
    end

    it 'returns its level as a symbol' do
      @message.level.should == :warning
    end

    it 'returns public attributes keyed by when it was logged' do
      @message.public_attributes.should == { @message.created_at => 'Push for `AFNetworking 1.2.0` has been pushed.' }
    end
  end
end
