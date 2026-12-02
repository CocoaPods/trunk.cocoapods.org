require File.expand_path('../spec_helper', __dir__)

module Pod::TrunkApp
  describe Pod do
    extend SpecHelpers::Fixtures

    before do
      @owner = create_owner
      @pod = create_pod('AFNetworking', @owner)
    end

    it 'returns public attributes' do
      @pod.public_attributes.keys.should == %w[name created_at updated_at]
    end

    it 'has owners' do
      other_owner = create_owner('jenny@example.com', 'Jenny Penny')
      @pod.add_owner(other_owner)
      @pod.owners.should == [@owner, other_owner]
    end

    it 'finds a pod by name' do
      Pod.find_by_name('AFNetworking').should == @pod
    end

    it 'does not find an unexisting pod' do
      Pod.find_by_name('CocoaLumberjack').should.be.nil
    end

    it 'does not find deleted pods' do
      @pod.update(:deleted => true)
      Pod.find_by_name('AFNetworking').should.be.nil
    end
  end
end
