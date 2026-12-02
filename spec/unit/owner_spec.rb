require File.expand_path('../spec_helper', __dir__)

module Pod::TrunkApp
  describe Owner do
    extend SpecHelpers::Fixtures

    before do
      @owner = create_owner('jenny@example.com', 'Jenny')
    end

    it 'coerces to JSON' do
      json = JSON.parse(@owner.to_json)
      json.keys.sort.should == %w[created_at email name]
    end

    it 'finds itself with an email address' do
      Owner.find_by_email(@owner.email).should == @owner
    end

    it 'normalizes the email address when finding by email address' do
      Owner.find_by_email(" #{@owner.email.upcase} ").should == @owner
    end

    it 'does not find an unknown email address' do
      Owner.find_by_email('nobody@example.com').should.be.nil
      Owner.find_by_email(nil).should.be.nil
    end

    it 'has pods' do
      pod = create_pod('AFNetworking', @owner)
      @owner.pods.should == [pod]
    end
  end
end
