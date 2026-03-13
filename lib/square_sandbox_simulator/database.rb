# frozen_string_literal: true

require "active_record"
require "logger"

module SquareSandboxSimulator
  # Standalone ActiveRecord connection manager for PostgreSQL.
  #
  # Provides database connectivity without requiring Rails.
  # Used for persisting Square sandbox data (locations, orders, etc.)
  # alongside the existing JSON-file and API-based workflows.
  #
  # When no DATABASE_URL is configured, the simulator falls back
  # to its original JSON-file behaviour -- call Database.connected?
  # to check before attempting DB operations.
  #
  # @example Connect and run migrations
  #   SquareSandboxSimulator::Database.connect!("postgres://localhost:5432/square_simulator_development")
  #   SquareSandboxSimulator::Database.migrate!
  #
  # @example Check availability for JSON fallback
  #   if SquareSandboxSimulator::Database.connected?
  #     # use ActiveRecord models
  #   else
  #     # fall back to JSON files
  #   end
  module Database
    # Directory containing ActiveRecord migration files
    MIGRATIONS_PATH = File.expand_path("db/migrate", __dir__).freeze

    # Default test database name
    TEST_DATABASE = "square_simulator_test"

    class << self
      # Create the database specified in the connection URL.
      #
      # Connects to the `postgres` maintenance database, issues
      # CREATE DATABASE, then disconnects.
      #
      # @param url [String] PostgreSQL connection URL
      # @return [void]
      def create!(url)
        db_name = URI.parse(url).path.delete_prefix("/")
        maintenance_url = url.sub(%r{/[^/]+\z}, "/postgres")

        ActiveRecord::Base.establish_connection(maintenance_url)
        ActiveRecord::Base.connection.create_database(db_name)
        SquareSandboxSimulator.logger.info("Database created: #{db_name}")
      rescue ActiveRecord::DatabaseAlreadyExists, ActiveRecord::StatementInvalid => e
        if e.message.include?("already exists")
          SquareSandboxSimulator.logger.info("Database already exists: #{db_name}")
        else
          raise
        end
      ensure
        ActiveRecord::Base.connection_pool.disconnect!
      end

      # Drop the database specified in the connection URL.
      #
      # @param url [String] PostgreSQL connection URL
      # @return [void]
      def drop!(url)
        db_name = URI.parse(url).path.delete_prefix("/")
        maintenance_url = url.sub(%r{/[^/]+\z}, "/postgres")

        ActiveRecord::Base.establish_connection(maintenance_url)
        ActiveRecord::Base.connection.drop_database(db_name)
        SquareSandboxSimulator.logger.info("Database dropped: #{db_name}")
      rescue ActiveRecord::StatementInvalid => e
        if e.message.include?("does not exist")
          SquareSandboxSimulator.logger.info("Database does not exist: #{db_name}")
        else
          raise
        end
      ensure
        ActiveRecord::Base.connection_pool.disconnect!
      end

      # Return the configured database URL from .env.json.
      #
      # @return [String] PostgreSQL URL
      # @raise [Error] if no DATABASE_URL is configured
      def database_url
        url = Configuration.database_url_from_file
        raise Error, "No DATABASE_URL found in .env.json" unless url

        url
      end

      # Establish a standalone ActiveRecord connection to PostgreSQL.
      #
      # @param url [String] A PostgreSQL connection URL
      #   (e.g. "postgres://user:pass@localhost:5432/square_simulator_development")
      # @return [void]
      # @raise [ArgumentError] if the URL is not a PostgreSQL URL
      # @raise [ActiveRecord::ConnectionNotEstablished] if the connection fails
      def connect!(url)
        unless url.match?(%r{\Apostgres(ql)?://}i)
          raise ArgumentError, "Expected a PostgreSQL URL (postgres:// or postgresql://), got: #{url.split('://').first}://"
        end

        ActiveRecord::Base.establish_connection(url)

        # Verify the connection is actually usable
        ActiveRecord::Base.connection.execute("SELECT 1")

        ActiveRecord::Base.logger = SquareSandboxSimulator.logger

        SquareSandboxSimulator.logger.info("Database connected: #{sanitize_url(url)}")
      end

      # Run pending migrations from lib/square_sandbox_simulator/db/migrate/.
      #
      # Uses ActiveRecord::MigrationContext for standalone (non-Rails) usage.
      #
      # @return [void]
      def migrate!
        ensure_connected!

        SquareSandboxSimulator.logger.info("Running migrations from #{MIGRATIONS_PATH}")

        context = ActiveRecord::MigrationContext.new(MIGRATIONS_PATH)
        context.migrate

        SquareSandboxSimulator.logger.info("Migrations complete")
      end

      # Seed the database with realistic Square data using FactoryBot.
      #
      # Delegates to {Seeder} which creates BusinessTypes, Categories,
      # and Items using factory attributes. Idempotent -- safe to call
      # multiple times without creating duplicates.
      #
      # @param business_type [Symbol, String, nil] Optional business type
      #   (e.g. :restaurant, :retail_clothing). Seeds all types if nil.
      # @return [Hash] Summary counts (:business_types, :categories, :items)
      def seed!(business_type: nil)
        ensure_connected!
        load_factories!

        # Default to configured business_type if none specified;
        # pass nil to Seeder to seed ALL types when config is also nil.
        business_type ||= SquareSandboxSimulator.configuration.business_type
        Seeder.seed!(business_type: business_type)
      end

      # Check whether a database connection is established and usable.
      #
      # Safe to call at any time -- returns false rather than raising
      # so callers can decide to fall back to JSON files.
      #
      # @return [Boolean]
      def connected?
        ActiveRecord::Base.connection_pool.with_connection do |conn|
          conn.active?
        end
      rescue StandardError
        false
      end

      # Disconnect from the database and clean up the connection pool.
      #
      # @return [void]
      def disconnect!
        ActiveRecord::Base.connection_pool.disconnect!
        SquareSandboxSimulator.logger.info("Database disconnected")
      end

      # Build the test database URL.
      #
      # @param base_url [String, nil] Base URL to derive test URL from.
      #   If nil, reads DATABASE_URL from .env.json and swaps the DB name.
      # @return [String] PostgreSQL URL pointing to the test database
      def test_database_url(base_url: nil)
        url = base_url || Configuration.database_url_from_file
        return "postgres://localhost:5432/#{TEST_DATABASE}" if url.nil?

        # Replace the database name in the URL with the test database name
        uri = URI.parse(url)
        uri.path = "/#{TEST_DATABASE}"
        uri.to_s
      rescue URI::InvalidURIError
        "postgres://localhost:5432/#{TEST_DATABASE}"
      end

      private

      # Raise if no database connection has been established yet.
      #
      # @raise [SquareSandboxSimulator::Error] when not connected
      def ensure_connected!
        return if connected?

        raise SquareSandboxSimulator::Error,
              "Database not connected. Call Database.connect!(url) first."
      end

      # Load FactoryBot factory definitions from the factories directory.
      # Guarded against repeated calls to avoid "Factory already registered" errors.
      #
      # @return [void]
      def load_factories!
        return if @factories_loaded

        require "factory_bot"

        factories_path = File.expand_path("db/factories", __dir__)
        FactoryBot.definition_file_paths = [factories_path] if Dir.exist?(factories_path)
        FactoryBot.find_definitions
        @factories_loaded = true
      rescue StandardError => e
        SquareSandboxSimulator.logger.warn("Could not load factories: #{e.message}")
      end

      # Strip credentials from a database URL for safe logging.
      #
      # @param url [String]
      # @return [String]
      def sanitize_url(url)
        uri = URI.parse(url)
        uri.user = "***" if uri.user
        uri.password = "***" if uri.password
        uri.to_s
      rescue URI::InvalidURIError
        url.gsub(%r{://[^@]+@}, "://***:***@")
      end
    end
  end
end
