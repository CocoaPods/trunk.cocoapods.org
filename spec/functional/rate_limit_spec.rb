require File.expand_path('../spec_helper', __dir__)
require 'rack/attack'

# Load the production rate limiting, with a tiny limit and an in-memory store
# instead of memcache.
ENV['HOURLY_RATE_LIMIT'] = '2'
ENV['RATE_LIMIT_MEMCACHE_HOSTS'] ||= '127.0.0.1:1'
ENV['RATE_LIMIT_MEMCACHE_USERNAME'] ||= 'test'
ENV['RATE_LIMIT_MEMCACHE_PASSWORD'] ||= 'test'
require 'config/rack_attack'

module SpecHelpers
  class RateLimitStore
    def initialize
      @counts = {}
    end

    def increment(key, amount, _options = {})
      @counts[key] = (@counts[key] || 0) + amount
    end

    def write(key, value, _options = {})
      @counts[key] = value
    end

    def read(key)
      @counts[key]
    end

    def delete(key)
      @counts.delete(key)
    end
  end
end

describe 'The app, concerning rate limiting' do
  extend SpecHelpers::Fixtures
  test_controller! Rack::Attack.new(Pod::TrunkApp::App)

  before do
    Rack::Attack.cache.store = SpecHelpers::RateLimitStore.new
    header 'X-Forwarded-Proto', 'https'
    header 'X-Forwarded-For', '203.0.113.9'
    create_pod('AFNetworking')
  end

  def statuses(paths)
    paths.map do |path|
      get path
      last_response.status
    end
  end

  it 'limits requests to any path' do
    statuses(%w[/api/v1/pods/AFNetworking /api/v1/owners/appie@example.com /]).should == [404, 404, 503]
  end

  it 'limits paths with repeated slashes' do
    statuses(%w[//api//v1//pods//AFNetworking /api/v1//pods/AFNetworking /api/v1/pods/AFNetworking]).should == [404, 404, 503]
  end

  it 'counts by the address Heroku forwards, ignoring a Forwarded header from the client' do
    spoofed = ['127.0.0.1', '198.51.100.1', '198.51.100.2'].map do |address|
      get '/api/v1/pods/AFNetworking', nil, 'HTTP_FORWARDED' => "for=#{address}"
      last_response.status
    end
    spoofed.should == [404, 404, 503]
  end

  it 'counts each client address separately' do
    statuses(%w[/ /]).should == [302, 302]
    header 'X-Forwarded-For', '198.51.100.7'
    statuses(%w[/]).should == [302]
  end
end
