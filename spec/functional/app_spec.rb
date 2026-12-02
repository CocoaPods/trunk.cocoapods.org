require File.expand_path('../spec_helper', __dir__)

module Pod::TrunkApp
  describe 'The app, being read-only' do
    extend SpecHelpers::Response
    extend SpecHelpers::Fixtures
    test_controller! App

    def record_count
      DB.tables.sum { |table| DB[table].count }
    end

    before do
      header 'X-Forwarded-Proto', 'https'
      @owner = create_owner
      @pod = create_pod('AFNetworking', @owner)
      publish(@pod.add_version(:name => '1.2.0'), @owner)
    end

    # Everything that used to change something, from `pod trunk`, the GitHub
    # post-receive hook, the disputes form and the admin area.
    writes = [
      [:post, '/api/v1/pods'],
      [:patch, '/api/v1/pods/AFNetworking/deprecated'],
      [:delete, '/api/v1/pods/AFNetworking/1.2.0'],
      [:patch, '/api/v1/pods/AFNetworking/owners'],
      [:delete, '/api/v1/pods/AFNetworking/owners/appie@example.com'],
      [:post, '/api/v1/sessions'],
      [:delete, '/api/v1/sessions'],
      [:delete, '/api/v1/sessions/all'],
      [:post, '/hooks/github-post-receive/'],
      [:post, '/disputes'],
      [:post, '/disputes/new'],
      [:put, '/manage/disputes/1'],
      [:post, '/manage/pods/AFNetworking/owners'],
      [:post, '/manage/owners/delete'],
    ]

    writes.each do |verb, path|
      it "refuses #{verb.upcase} #{path} without touching the database" do
        write = lambda do
          send(verb, path, { :email => 'other@example.com' }.to_json,
               'CONTENT_TYPE' => 'application/json', 'HTTP_AUTHORIZATION' => 'Token 34jk45df98')
        end
        write.should.not.change { record_count }
        last_response.status.should == 403
        last_response.content_type.should == 'application/json'
        json_response['error'].should == ReadOnly::MESSAGE
      end
    end

    it 'explains that Trunk is read-only in the message `pod trunk` shows' do
      post '/api/v1/pods'
      json_response['error'].should.match /became read-only on December 2nd 2026/
      json_response['error'].should.include 'https://blog.cocoapods.org/CocoaPods-Specs-Repo/'
      json_response['error'].should.include 'info@cocoapods.org'
    end

    it 'refuses every method but GET and HEAD, whatever the path' do
      %w[POST PUT PATCH DELETE OPTIONS TRACE CONNECT PROPFIND].each do |method|
        ['/api/v1/pods/AFNetworking', '/api/v1/owners/appie@example.com', '/', '/.well-known/acme-challenge/x'].each do |path|
          request(path, :method => method)
          last_response.status.should == 403
        end
      end
    end

    it 'does not let a POST pass itself off as a GET' do
      post '/api/v1/pods/AFNetworking?_method=GET', '_method' => 'GET'
      last_response.status.should == 403
      post '/api/v1/pods/AFNetworking', nil, 'HTTP_X_HTTP_METHOD_OVERRIDE' => 'GET'
      last_response.status.should == 403
    end

    it 'refuses to say who you are, since there are no sessions anymore' do
      get '/api/v1/sessions', nil, 'HTTP_AUTHORIZATION' => 'Token 34jk45df98'
      last_response.status.should == 403
      json_response['error'].should == ReadOnly::MESSAGE
    end

    it 'serves pods and owners' do
      get '/api/v1/pods/AFNetworking'
      last_response.status.should == 200
      json_response['versions'].map { |version| version['name'] }.should == ['1.2.0']

      get '/api/v1/owners/appie@example.com'
      last_response.status.should == 200
      json_response['pods'].map { |pod| pod['name'] }.should == ['AFNetworking']
    end

    it 'does not parse a body sent with a GET' do
      Rack::Multipart.expects(:parse_multipart).never
      body = "--AaB03x\r\nContent-Disposition: form-data; name=\"file\"; filename=\"evil.bin\"\r\n" \
             "Content-Type: application/octet-stream\r\n\r\n#{'x' * 1024}\r\n--AaB03x--\r\n"
      get '/api/v1/pods/AFNetworking', nil,
          :input => body, 'CONTENT_TYPE' => 'multipart/form-data; boundary=AaB03x', 'CONTENT_LENGTH' => body.bytesize.to_s
      last_response.status.should == 200
      get '/api/v1/pods/AFNetworking', nil,
          :input => 'evil=1', 'CONTENT_TYPE' => 'application/x-www-form-urlencoded', 'CONTENT_LENGTH' => '6'
      last_response.status.should == 200
      last_request.env['rack.request.form_hash'].should == {}
    end

    it 'refuses paths that are not valid UTF-8 instead of erroring' do
      ['/api/v1/pods/%FF', '/api/v1/pods/a%00b', '/api/v1/pods/AFNetworking/versions/%FF',
       '/api/v1/pods/%FF/specs/latest', '/api/v1/owners/%FF'].each do |path|
        get path
        last_response.status.should == 400
        json_response['error'].should == 'The request path is not valid UTF-8.'
      end
    end

    it 'does not spend time on a long If-None-Match header' do
      header 'If-None-Match', "a#{' ' * (64 * 1024)}x,"
      started = Time.now
      get '/api/v1/pods/AFNetworking/specs/latest'
      (Time.now - started).should < 1
      last_response.status.should == 302
      last_response.headers['ETag'].should.be.nil
    end

    it 'answers HEAD requests' do
      head '/api/v1/pods/AFNetworking'
      last_response.status.should == 200
      last_response.body.should.be.empty
    end

    it 'no longer serves the disputes, session verification, admin or asset pages' do
      ['/disputes', '/disputes/', '/disputes/new?pods[]=AFNetworking', '/disputes/thanks',
       '/sessions/verify/abc', '/manage', '/manage/pods', '/manage/commits',
       '/assets/app.css', '/app.js', '/hooks/github-post-receive/'].each do |path|
        get path
        last_response.status.should == 404
      end
    end

    it 'redirects the root to the read-only announcement' do
      get '/'
      last_response.status.should == 302
      last_response.headers['Location'].should == 'https://blog.cocoapods.org/CocoaPods-Specs-Repo/'
    end

    it 'sends security headers with every response' do
      ['/api/v1/pods/AFNetworking', '/api/v1/pods/Nope', '/', '/nope'].each do |path|
        get path
        last_response.headers['Content-Security-Policy'].should == "default-src 'none'; frame-ancestors 'none'"
        last_response.headers['X-Content-Type-Options'].should == 'nosniff'
        last_response.headers['X-Frame-Options'].should == 'DENY'
        last_response.headers['Referrer-Policy'].should == 'no-referrer'
        last_response.headers['Strict-Transport-Security'].should.not.be.nil
      end
      post '/api/v1/pods'
      last_response.headers['Content-Security-Policy'].should == "default-src 'none'; frame-ancestors 'none'"
    end

    it 'does not set cookies' do
      get '/api/v1/pods/AFNetworking'
      last_response.headers['Set-Cookie'].should.be.nil
    end
  end

  describe 'The app, concerning HTTPS' do
    test_controller! App

    it 'allows HTTPS URLs' do
      get 'https://example.org/api/v1/pods/Nope'
      last_response.status.should == 404
    end

    it 'allows forwarded HTTP URLs' do
      get 'http://example.org/api/v1/pods/Nope', {}, 'HTTP_X_FORWARDED_PROTO' => 'https'
      last_response.status.should == 404
    end

    it 'redirects HTTP URLs to HTTPS' do
      get 'http://example.org/api/v1/pods/Nope'
      last_response.status.should == 301
      last_response.headers['Location'].should == 'https://example.org/api/v1/pods/Nope'
    end
  end
end
