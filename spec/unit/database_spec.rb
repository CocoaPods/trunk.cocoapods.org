require File.expand_path('../spec_helper', __dir__)
require 'open3'
require 'rbconfig'

describe 'The database connection' do
  # The specs themselves run with writes allowed, so boot the app in a fresh
  # process to see what it does on its own.
  def boot_and_insert(env)
    script = <<~RUBY
      require 'bundler/setup'
      $LOAD_PATH.unshift(#{ROOT.inspect})
      require 'config/init'
      puts "statement_timeout=\#{DB.get(Sequel.function(:current_setting, 'statement_timeout'))}"
      DB.transaction(:rollback => :always) do
        DB[:owners].insert(:email => 'read-only@example.com', :name => 'Read Only')
      end
      puts 'Inserted a row.'
    RUBY
    env = { 'RACK_ENV' => 'test', 'TRUNK_APP_LOG_TO_STDOUT' => 'true', 'TRUNK_DB_ALLOW_WRITES' => nil }.merge(env)
    Open3.capture2e(env, RbConfig.ruby, '-e', script, :chdir => ROOT)
  end

  it 'refuses writes by default' do
    output, status = boot_and_insert({})
    status.should.not.be.success
    output.should.include 'cannot execute INSERT in a read-only transaction'
    output.should.not.include 'Inserted a row.'
  end

  it 'cuts off slow queries' do
    output, = boot_and_insert({})
    output.should.include 'statement_timeout=15s'
  end

  it 'allows writes when TRUNK_DB_ALLOW_WRITES is set' do
    output, status = boot_and_insert('TRUNK_DB_ALLOW_WRITES' => 'true')
    output.should.include 'Inserted a row.'
    status.should.be.success
  end
end
