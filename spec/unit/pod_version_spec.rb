require File.expand_path('../spec_helper', __dir__)

module Pod::TrunkApp
  describe PodVersion do
    extend SpecHelpers::Fixtures

    before do
      @committer = create_owner
      @pod = create_pod('AFNetworking', @committer)
      @version = @pod.add_version(:name => '1.2.0')
    end

    it 'returns public attributes' do
      @version.public_attributes.keys.should == %w[name created_at]
    end

    it 'is not published without commits' do
      @version.should.not.be.published
    end

    it 'is published if it has commits' do
      publish(@version, @committer)
      @version.should.be.published
    end

    it 'is not published once deleted' do
      publish(@version, @committer)
      @version.update(:deleted => true)
      @version.should.not.be.published
    end

    it 'has been last published by the last pushed commit' do
      publish(@version, @committer)
      last_commit = publish(@version, @committer, '7f694a5c1e43543a803b5d20d8892512aae375f3')
      @version.last_published_by.should == last_commit
      @version.commit_sha.should == last_commit.sha
      last_commit.committer.should == @committer
    end

    it 'returns the destination path in the repo' do
      publish(@version, @committer)
      @version.destination_path.should == 'Specs/AFNetworking/1.2.0/AFNetworking.podspec.json'
    end

    describe 'when prefix_lengths are set on the metadata' do
      extend SpecHelpers::Fixtures

      before do
        PodVersion::SOURCE_METADATA.stubs(:prefix_lengths).returns([1, 1, 1])
        publish(@version, @committer)
      end

      it 'returns the sharded destination path for versions published after sharding' do
        @version.destination_path.should == 'Specs/a/7/5/AFNetworking/1.2.0/AFNetworking.podspec.json'
      end

      it 'returns the unsharded destination path for versions published before sharding' do
        @version.commits_dataset.update(:created_at => DateTime.new(2015))
        @version.refresh
        @version.destination_path.should == 'Specs/AFNetworking/1.2.0/AFNetworking.podspec.json'
      end

      it 'returns a URL from where the spec data can be retrieved' do
        expected = 'https://raw.githubusercontent.com/CocoaPods/Specs/' \
                   "3ca23060197547eef92983f15590b5a87270615f/#{@version.destination_path}"
        @version.data_url.should == expected
      end
    end

    it 'does not escape the pod name in the URL from where the spec data can be retrieved' do
      pod = create_pod('NSAttributedString-@+CCLFormat')
      version = pod.add_version(:name => '1.2.0')
      publish(version, @committer)
      expected = 'https://raw.githubusercontent.com/CocoaPods/Specs/' \
                 '3ca23060197547eef92983f15590b5a87270615f/Specs/' \
                 'NSAttributedString-@+CCLFormat/1.2.0/NSAttributedString-@+CCLFormat.podspec.json'
      version.data_url.should == expected
    end
  end
end
