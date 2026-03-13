# frozen_string_literal: true

require "simplecov"
SimpleCov.start do
  add_filter "/spec/"
  add_filter "/vendor/"
  enable_coverage :branch
  minimum_coverage line: 95, branch: 60
end

require "bundler/setup"
require "square_sandbox_simulator"
require "webmock/rspec"
require "vcr"
require "json"

# Disable real HTTP connections in tests
WebMock.disable_net_connect!(allow_localhost: true)

# Load config from .env.json for integration tests.
def load_env_json
  env_path = File.expand_path("../.env.json", __dir__)
  return {} unless File.exist?(env_path)

  JSON.parse(File.read(env_path))
end

# VCR configuration
VCR.configure do |config|
  config.cassette_library_dir = "spec/cassettes"
  config.hook_into :webmock
  config.configure_rspec_metadata!

  # Allow HTTP connections when VCR is managing (recording/replaying)
  config.allow_http_connections_when_no_cassette = false

  # Filter sensitive data
  env_data = load_env_json
  config.filter_sensitive_data("<SQUARE_ACCESS_TOKEN>") { env_data["SQUARE_ACCESS_TOKEN"] }
  config.filter_sensitive_data("<SQUARE_LOCATION_ID>") { env_data["SQUARE_LOCATION_ID"] }

  # Also filter from ENV variables
  config.filter_sensitive_data("<SQUARE_ACCESS_TOKEN>") { ENV.fetch("SQUARE_ACCESS_TOKEN", nil) }
  config.filter_sensitive_data("<SQUARE_LOCATION_ID>") { ENV.fetch("SQUARE_LOCATION_ID", nil) }

  # Allow re-recording cassettes - :new_episodes records new requests
  config.default_cassette_options = {
    record: :new_episodes,
    match_requests_on: %i[method uri body],
  }

  # Ignore non-Square requests (like localhost)
  config.ignore_localhost = true
end

RSpec.configure do |config|
  # Enable flags like --only-failures and --next-failure
  config.example_status_persistence_file_path = ".rspec_status"

  # Disable RSpec exposing methods globally on `Module` and `main`
  config.disable_monkey_patching!

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end

  # -- FactoryBot ------------------------------------------------
  require "factory_bot"

  config.include FactoryBot::Syntax::Methods

  factories_path = File.expand_path("../lib/square_sandbox_simulator/db/factories", __dir__)
  if Dir.exist?(factories_path) && FactoryBot.factories.none? { |f| f.name == :business_type }
    FactoryBot.definition_file_paths = [factories_path]
    FactoryBot.find_definitions
  end

  # -- Database & DatabaseCleaner ---------------------------------
  # Connect to test database if available.
  if defined?(SquareSandboxSimulator::Database)
    test_db_url = SquareSandboxSimulator::Database.test_database_url
    begin
      SquareSandboxSimulator::Database.connect!(test_db_url)
      require "database_cleaner/active_record"

      config.before(:suite) do
        DatabaseCleaner.strategy = :transaction
        DatabaseCleaner.clean_with(:truncation)
      end

      config.around do |example|
        DatabaseCleaner.cleaning { example.run }
      end
    rescue StandardError
      # Database not available -- non-DB specs will still run fine
    end
  end
end

# Create a test configuration that doesn't require env vars
def create_test_config
  config = SquareSandboxSimulator::Configuration.allocate
  config.instance_variable_set(:@location_id, "TEST_LOCATION_ID")
  config.instance_variable_set(:@access_token, "TEST_ACCESS_TOKEN")
  config.instance_variable_set(:@environment, "https://connect.squareupsandbox.com/")
  config.instance_variable_set(:@square_version, "2024-12-18")
  config.instance_variable_set(:@log_level, Logger::ERROR)
  config.instance_variable_set(:@tax_rate, 8.25)
  config
end

# Stub environment variables for tests that need Configuration.new
def stub_square_credentials
  SquareSandboxSimulator.configuration = create_test_config
end
