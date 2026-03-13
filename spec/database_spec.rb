# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Database do
  let(:test_url) { "postgres://user:pass@localhost:5432/square_simulator_test" }
  let(:maintenance_url) { "postgres://user:pass@localhost:5432/postgres" }
  let(:connection_pool) { instance_double(ActiveRecord::ConnectionAdapters::ConnectionPool) }
  let(:connection) { double("Connection", active?: true) }
  let(:logger) { instance_double(Logger, info: nil, warn: nil, debug: nil, error: nil) }

  before do
    stub_square_credentials
    allow(SquareSandboxSimulator).to receive(:logger).and_return(logger)
  end

  describe ".create!" do
    before do
      allow(ActiveRecord::Base).to receive(:establish_connection)
      allow(ActiveRecord::Base).to receive_messages(connection_pool: connection_pool, connection: connection)
      allow(connection_pool).to receive(:disconnect!)
    end

    it "creates the database and logs success" do
      allow(connection).to receive(:create_database).with("square_simulator_test")

      described_class.create!(test_url)

      expect(ActiveRecord::Base).to have_received(:establish_connection).with(maintenance_url)
      expect(connection).to have_received(:create_database).with("square_simulator_test")
      expect(logger).to have_received(:info).with("Database created: square_simulator_test")
    end

    it "handles DatabaseAlreadyExists gracefully" do
      error = ActiveRecord::DatabaseAlreadyExists.new("database already exists")
      allow(connection).to receive(:create_database).and_raise(error)

      expect { described_class.create!(test_url) }.not_to raise_error

      expect(logger).to have_received(:info).with("Database already exists: square_simulator_test")
    end

    it "handles StatementInvalid with 'already exists' message gracefully" do
      error = ActiveRecord::StatementInvalid.new("PG::DuplicateDatabase: ERROR:  database \"square_simulator_test\" already exists")
      allow(connection).to receive(:create_database).and_raise(error)

      expect { described_class.create!(test_url) }.not_to raise_error

      expect(logger).to have_received(:info).with("Database already exists: square_simulator_test")
    end

    it "re-raises StatementInvalid for other errors" do
      error = ActiveRecord::StatementInvalid.new("PG::InsufficientPrivilege: permission denied")
      allow(connection).to receive(:create_database).and_raise(error)

      expect { described_class.create!(test_url) }.to raise_error(ActiveRecord::StatementInvalid, /permission denied/)
    end

    it "always disconnects the connection pool" do
      allow(connection).to receive(:create_database).and_raise(RuntimeError, "unexpected")

      begin
        described_class.create!(test_url)
      rescue RuntimeError
        nil
      end

      expect(connection_pool).to have_received(:disconnect!)
    end
  end

  describe ".drop!" do
    before do
      allow(ActiveRecord::Base).to receive(:establish_connection)
      allow(ActiveRecord::Base).to receive_messages(connection_pool: connection_pool, connection: connection)
      allow(connection_pool).to receive(:disconnect!)
    end

    it "drops the database and logs success" do
      allow(connection).to receive(:drop_database).with("square_simulator_test")

      described_class.drop!(test_url)

      expect(ActiveRecord::Base).to have_received(:establish_connection).with(maintenance_url)
      expect(connection).to have_received(:drop_database).with("square_simulator_test")
      expect(logger).to have_received(:info).with("Database dropped: square_simulator_test")
    end

    it "handles 'does not exist' StatementInvalid gracefully" do
      error = ActiveRecord::StatementInvalid.new("PG::InvalidCatalogName: ERROR:  database \"square_simulator_test\" does not exist")
      allow(connection).to receive(:drop_database).and_raise(error)

      expect { described_class.drop!(test_url) }.not_to raise_error

      expect(logger).to have_received(:info).with("Database does not exist: square_simulator_test")
    end

    it "re-raises StatementInvalid for other errors" do
      error = ActiveRecord::StatementInvalid.new("PG::ObjectInUse: database is being accessed by other users")
      allow(connection).to receive(:drop_database).and_raise(error)

      expect { described_class.drop!(test_url) }.to raise_error(ActiveRecord::StatementInvalid, /being accessed/)
    end

    it "always disconnects the connection pool" do
      allow(connection).to receive(:drop_database).and_raise(RuntimeError, "unexpected")

      begin
        described_class.drop!(test_url)
      rescue RuntimeError
        nil
      end

      expect(connection_pool).to have_received(:disconnect!)
    end
  end

  describe ".database_url" do
    it "returns the URL from Configuration when present" do
      allow(SquareSandboxSimulator::Configuration).to receive(:database_url_from_file).and_return("postgres://localhost/my_db")

      expect(described_class.database_url).to eq("postgres://localhost/my_db")
    end

    it "raises an error when no DATABASE_URL is configured" do
      allow(SquareSandboxSimulator::Configuration).to receive(:database_url_from_file).and_return(nil)

      expect { described_class.database_url }.to raise_error(
        SquareSandboxSimulator::Error, "No DATABASE_URL found in .env.json"
      )
    end
  end

  describe ".connect!" do
    before do
      allow(ActiveRecord::Base).to receive(:establish_connection)
      allow(ActiveRecord::Base).to receive(:connection).and_return(connection)
      allow(ActiveRecord::Base).to receive(:logger=)
      allow(connection).to receive(:execute).with("SELECT 1")
    end

    it "establishes a connection with a postgres:// URL" do
      described_class.connect!(test_url)

      expect(ActiveRecord::Base).to have_received(:establish_connection).with(test_url)
    end

    it "accepts postgresql:// URLs" do
      postgresql_url = "postgresql://user:pass@localhost:5432/mydb"

      described_class.connect!(postgresql_url)

      expect(ActiveRecord::Base).to have_received(:establish_connection).with(postgresql_url)
    end

    it "verifies the connection with SELECT 1" do
      described_class.connect!(test_url)

      expect(connection).to have_received(:execute).with("SELECT 1")
    end

    it "sets the ActiveRecord logger" do
      described_class.connect!(test_url)

      expect(ActiveRecord::Base).to have_received(:logger=).with(logger)
    end

    it "logs the sanitized connection URL" do
      described_class.connect!(test_url)

      expect(logger).to have_received(:info).with(/Database connected:.*\*\*\*/)
    end

    it "raises ArgumentError for non-postgres URLs" do
      expect { described_class.connect!("mysql://localhost/db") }.to raise_error(
        ArgumentError, %r{Expected a PostgreSQL URL.*got: mysql://}
      )
    end

    it "raises ArgumentError for sqlite URLs" do
      expect { described_class.connect!("sqlite3:///tmp/db.sqlite3") }.to raise_error(
        ArgumentError, /Expected a PostgreSQL URL/
      )
    end

    it "is case-insensitive for the scheme" do
      url = "POSTGRES://localhost:5432/mydb"

      described_class.connect!(url)

      expect(ActiveRecord::Base).to have_received(:establish_connection).with(url)
    end
  end

  describe ".migrate!" do
    let(:migration_context) { instance_double(ActiveRecord::MigrationContext) }

    before do
      allow(ActiveRecord::MigrationContext).to receive(:new).and_return(migration_context)
      allow(migration_context).to receive(:migrate)
    end

    context "when connected" do
      before do
        allow(described_class).to receive(:connected?).and_return(true)
      end

      it "runs migrations from the MIGRATIONS_PATH" do
        described_class.migrate!

        expect(ActiveRecord::MigrationContext).to have_received(:new).with(
          SquareSandboxSimulator::Database::MIGRATIONS_PATH,
        )
        expect(migration_context).to have_received(:migrate)
      end

      it "logs before and after migration" do
        described_class.migrate!

        expect(logger).to have_received(:info).with(/Running migrations from/)
        expect(logger).to have_received(:info).with("Migrations complete")
      end
    end

    context "when not connected" do
      before do
        allow(described_class).to receive(:connected?).and_return(false)
      end

      it "raises an error" do
        expect { described_class.migrate! }.to raise_error(
          SquareSandboxSimulator::Error, /Database not connected/
        )
      end
    end
  end

  describe ".seed!" do
    context "when connected" do
      before do
        allow(described_class).to receive(:connected?).and_return(true)
        # Stub load_factories! via the private method
        allow(described_class).to receive(:load_factories!)
      end

      it "delegates to Seeder with the given business_type" do
        result = { business_types: 1, categories: 3, items: 10 }
        allow(SquareSandboxSimulator::Seeder).to receive(:seed!).with(business_type: :restaurant).and_return(result)

        expect(described_class.seed!(business_type: :restaurant)).to eq(result)
      end

      it "falls back to configured business_type when none specified" do
        config = SquareSandboxSimulator.configuration
        allow(config).to receive(:business_type).and_return(:retail_clothing)
        allow(SquareSandboxSimulator::Seeder).to receive(:seed!).with(business_type: :retail_clothing).and_return({})

        described_class.seed!

        expect(SquareSandboxSimulator::Seeder).to have_received(:seed!).with(business_type: :retail_clothing)
      end

      it "passes nil to Seeder when both argument and config are nil" do
        config = SquareSandboxSimulator.configuration
        allow(config).to receive(:business_type).and_return(nil)
        allow(SquareSandboxSimulator::Seeder).to receive(:seed!).with(business_type: nil).and_return({})

        described_class.seed!

        expect(SquareSandboxSimulator::Seeder).to have_received(:seed!).with(business_type: nil)
      end
    end

    context "when not connected" do
      before do
        allow(described_class).to receive(:connected?).and_return(false)
      end

      it "raises an error" do
        expect { described_class.seed! }.to raise_error(
          SquareSandboxSimulator::Error, /Database not connected/
        )
      end
    end
  end

  describe ".connected?" do
    it "returns true when the connection is active" do
      allow(ActiveRecord::Base).to receive(:connection_pool).and_return(connection_pool)
      allow(connection_pool).to receive(:with_connection).and_yield(connection)
      allow(connection).to receive(:active?).and_return(true)

      expect(described_class.connected?).to be true
    end

    it "returns false when the connection is not active" do
      allow(ActiveRecord::Base).to receive(:connection_pool).and_return(connection_pool)
      allow(connection_pool).to receive(:with_connection).and_yield(connection)
      allow(connection).to receive(:active?).and_return(false)

      expect(described_class.connected?).to be false
    end

    it "returns false when a StandardError is raised" do
      allow(ActiveRecord::Base).to receive(:connection_pool).and_raise(ActiveRecord::ConnectionNotEstablished)

      expect(described_class.connected?).to be false
    end

    it "returns false on any other StandardError subclass" do
      allow(ActiveRecord::Base).to receive(:connection_pool).and_raise(RuntimeError, "pool gone")

      expect(described_class.connected?).to be false
    end
  end

  describe ".disconnect!" do
    it "disconnects the connection pool" do
      allow(ActiveRecord::Base).to receive(:connection_pool).and_return(connection_pool)
      allow(connection_pool).to receive(:disconnect!)

      described_class.disconnect!

      expect(connection_pool).to have_received(:disconnect!)
    end

    it "logs a disconnection message" do
      allow(ActiveRecord::Base).to receive(:connection_pool).and_return(connection_pool)
      allow(connection_pool).to receive(:disconnect!)

      described_class.disconnect!

      expect(logger).to have_received(:info).with("Database disconnected")
    end
  end

  describe ".test_database_url" do
    it "replaces the database name with the test database name" do
      url = described_class.test_database_url(base_url: "postgres://user:pass@localhost:5432/square_simulator_development")

      expect(url).to eq("postgres://user:pass@localhost:5432/square_simulator_test")
    end

    it "preserves host, port, and credentials" do
      url = described_class.test_database_url(base_url: "postgres://admin:secret@db.example.com:9999/production")

      expect(url).to include("admin:secret@db.example.com:9999")
      expect(url).to end_with("/square_simulator_test")
    end

    it "reads from Configuration when base_url is nil" do
      allow(SquareSandboxSimulator::Configuration).to receive(:database_url_from_file)
        .and_return("postgres://localhost:5432/square_simulator_development")

      url = described_class.test_database_url

      expect(url).to eq("postgres://localhost:5432/square_simulator_test")
    end

    it "returns a default localhost URL when both base_url and config are nil" do
      allow(SquareSandboxSimulator::Configuration).to receive(:database_url_from_file).and_return(nil)

      url = described_class.test_database_url

      expect(url).to eq("postgres://localhost:5432/square_simulator_test")
    end

    it "returns a default localhost URL for an invalid URI" do
      url = described_class.test_database_url(base_url: "not a valid %%% uri")

      expect(url).to eq("postgres://localhost:5432/square_simulator_test")
    end
  end

  describe "private helpers" do
    describe ".ensure_connected!" do
      it "raises when not connected" do
        allow(described_class).to receive(:connected?).and_return(false)

        expect { described_class.send(:ensure_connected!) }.to raise_error(
          SquareSandboxSimulator::Error, "Database not connected. Call Database.connect!(url) first."
        )
      end

      it "does not raise when connected" do
        allow(described_class).to receive(:connected?).and_return(true)

        expect { described_class.send(:ensure_connected!) }.not_to raise_error
      end
    end

    describe ".load_factories!" do
      before do
        # Reset the instance variable so each test starts fresh
        described_class.instance_variable_set(:@factories_loaded, nil)
      end

      after do
        described_class.instance_variable_set(:@factories_loaded, nil)
      end

      it "loads FactoryBot definitions" do
        allow(FactoryBot).to receive(:definition_file_paths=)
        allow(FactoryBot).to receive(:find_definitions)
        allow(Dir).to receive(:exist?).and_return(true)

        described_class.send(:load_factories!)

        expect(FactoryBot).to have_received(:find_definitions)
      end

      it "only loads factories once (guard against repeated calls)" do
        allow(FactoryBot).to receive(:definition_file_paths=)
        allow(FactoryBot).to receive(:find_definitions)
        allow(Dir).to receive(:exist?).and_return(true)

        described_class.send(:load_factories!)
        described_class.send(:load_factories!)

        expect(FactoryBot).to have_received(:find_definitions).once
      end

      it "logs a warning when factory loading fails" do
        allow(FactoryBot).to receive(:definition_file_paths=)
        allow(FactoryBot).to receive(:find_definitions).and_raise(StandardError, "factory error")
        allow(Dir).to receive(:exist?).and_return(true)

        described_class.send(:load_factories!)

        expect(logger).to have_received(:warn).with("Could not load factories: factory error")
      end

      it "skips setting definition_file_paths when directory does not exist" do
        allow(Dir).to receive(:exist?).and_return(false)
        allow(FactoryBot).to receive(:definition_file_paths=)
        allow(FactoryBot).to receive(:find_definitions)

        described_class.send(:load_factories!)

        expect(FactoryBot).not_to have_received(:definition_file_paths=)
      end
    end

    describe ".sanitize_url" do
      it "replaces user and password with asterisks" do
        result = described_class.send(:sanitize_url, "postgres://admin:s3cret@localhost:5432/mydb")

        expect(result).to include("***")
        expect(result).not_to include("admin")
        expect(result).not_to include("s3cret")
        expect(result).to include("localhost:5432/mydb")
      end

      it "replaces user-only credentials" do
        result = described_class.send(:sanitize_url, "postgres://admin@localhost:5432/mydb")

        expect(result).to include("***@")
        expect(result).not_to include("admin")
      end

      it "masks user but leaves password nil when URL has user without password" do
        result = described_class.send(:sanitize_url, "postgres://user@localhost:5432/db")

        expect(result).to eq("postgres://***@localhost:5432/db")
        expect(result).not_to include("user@")
        # Ensure no password placeholder is injected
        expect(result).not_to include("***:***")
      end

      it "returns the URL unchanged when there are no credentials" do
        url = "postgres://localhost:5432/mydb"
        result = described_class.send(:sanitize_url, url)

        expect(result).to eq(url)
      end

      it "handles invalid URIs with a regex fallback" do
        result = described_class.send(:sanitize_url, "postgres://user:pass@host:5432/db%%invalid")

        expect(result).to include("***:***@")
        expect(result).not_to include("user:pass@")
      end
    end
  end

  describe "MIGRATIONS_PATH" do
    it "points to the db/migrate directory under the library" do
      expect(described_class::MIGRATIONS_PATH).to end_with("lib/square_sandbox_simulator/db/migrate")
    end
  end

  describe "TEST_DATABASE" do
    it "is square_simulator_test" do
      expect(described_class::TEST_DATABASE).to eq("square_simulator_test")
    end
  end

  describe ".sanitize_url with user-only URI" do
    it "masks user in URL that has a user component" do
      result = described_class.send(:sanitize_url, "postgres://myuser@localhost:5432/mydb")

      expect(result).to include("***@")
      expect(result).not_to include("myuser")
    end
  end
end
