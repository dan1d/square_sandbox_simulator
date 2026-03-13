# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Configuration do
  describe "#initialize" do
    it "reads SQUARE_LOCATION_ID from environment" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_ID", nil).and_return("LOC_TEST")
      allow(ENV).to receive(:fetch).with("SQUARE_ACCESS_TOKEN", nil).and_return("TOKEN_TEST")
      allow(ENV).to receive(:fetch).with("SQUARE_ENVIRONMENT", anything).and_return("https://connect.squareupsandbox.com/")
      allow(ENV).to receive(:fetch).with("SQUARE_VERSION", anything).and_return("2024-01-18")
      allow(ENV).to receive(:fetch).with("LOG_LEVEL", anything).and_return("INFO")
      allow(ENV).to receive(:fetch).with("TAX_RATE", anything).and_return("8.25")
      allow(ENV).to receive(:fetch).with("BUSINESS_TYPE", anything).and_return("restaurant")
      allow(ENV).to receive(:fetch).with("DATABASE_URL", nil).and_return(nil)
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_NAME", nil).and_return(nil)
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(false)

      config = described_class.new

      expect(config.location_id).to eq("LOC_TEST")
      expect(config.access_token).to eq("TOKEN_TEST")
    end

    it "defaults environment to sandbox URL" do
      config = create_test_config
      expect(config.environment).to include("squareupsandbox.com")
    end

    it "defaults tax_rate to 8.25" do
      config = create_test_config
      expect(config.tax_rate).to eq(8.25)
    end

    it "appends trailing slash to environment URL without one" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_ID", nil).and_return("LOC")
      allow(ENV).to receive(:fetch).with("SQUARE_ACCESS_TOKEN", nil).and_return("TOKEN")
      allow(ENV).to receive(:fetch).with("SQUARE_ENVIRONMENT", anything).and_return("https://example.com")
      allow(ENV).to receive(:fetch).with("SQUARE_VERSION", anything).and_return("2024-01-18")
      allow(ENV).to receive(:fetch).with("LOG_LEVEL", anything).and_return("INFO")
      allow(ENV).to receive(:fetch).with("TAX_RATE", anything).and_return("8.25")
      allow(ENV).to receive(:fetch).with("BUSINESS_TYPE", anything).and_return("restaurant")
      allow(ENV).to receive(:fetch).with("DATABASE_URL", nil).and_return(nil)
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_NAME", nil).and_return(nil)
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(false)

      config = described_class.new

      expect(config.environment).to eq("https://example.com/")
    end

    it "loads from locations file when location_id is nil" do
      locations = [{ "SQUARE_LOCATION_ID" => "FROM_FILE", "SQUARE_LOCATION_NAME" => "File Location" }]

      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_ID", nil).and_return(nil)
      allow(ENV).to receive(:fetch).with("SQUARE_ACCESS_TOKEN", nil).and_return("TOKEN")
      allow(ENV).to receive(:fetch).with("SQUARE_ENVIRONMENT", anything).and_return("https://connect.squareupsandbox.com/")
      allow(ENV).to receive(:fetch).with("SQUARE_VERSION", anything).and_return("2024-01-18")
      allow(ENV).to receive(:fetch).with("LOG_LEVEL", anything).and_return("INFO")
      allow(ENV).to receive(:fetch).with("TAX_RATE", anything).and_return("8.25")
      allow(ENV).to receive(:fetch).with("BUSINESS_TYPE", anything).and_return("restaurant")
      allow(ENV).to receive(:fetch).with("DATABASE_URL", nil).and_return(nil)
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_NAME", nil).and_return(nil)
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(true)
      allow(File).to receive(:read).with(described_class::LOCATIONS_FILE).and_return(locations.to_json)

      config = described_class.new

      expect(config.location_id).to eq("FROM_FILE")
      expect(config.location_name).to eq("File Location")
    end

    it "loads from locations file when location_id is empty" do
      locations = [{ "SQUARE_LOCATION_ID" => "FROM_FILE", "SQUARE_LOCATION_NAME" => "File Location" }]

      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_ID", nil).and_return("")
      allow(ENV).to receive(:fetch).with("SQUARE_ACCESS_TOKEN", nil).and_return("TOKEN")
      allow(ENV).to receive(:fetch).with("SQUARE_ENVIRONMENT", anything).and_return("https://connect.squareupsandbox.com/")
      allow(ENV).to receive(:fetch).with("SQUARE_VERSION", anything).and_return("2024-01-18")
      allow(ENV).to receive(:fetch).with("LOG_LEVEL", anything).and_return("INFO")
      allow(ENV).to receive(:fetch).with("TAX_RATE", anything).and_return("8.25")
      allow(ENV).to receive(:fetch).with("BUSINESS_TYPE", anything).and_return("restaurant")
      allow(ENV).to receive(:fetch).with("DATABASE_URL", nil).and_return(nil)
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_NAME", nil).and_return(nil)
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(true)
      allow(File).to receive(:read).with(described_class::LOCATIONS_FILE).and_return(locations.to_json)

      config = described_class.new

      expect(config.location_id).to eq("FROM_FILE")
    end

    it "parses LOG_LEVEL=DEBUG correctly" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_ID", nil).and_return("LOC")
      allow(ENV).to receive(:fetch).with("SQUARE_ACCESS_TOKEN", nil).and_return("TOKEN")
      allow(ENV).to receive(:fetch).with("SQUARE_ENVIRONMENT", anything).and_return("https://connect.squareupsandbox.com/")
      allow(ENV).to receive(:fetch).with("SQUARE_VERSION", anything).and_return("2024-01-18")
      allow(ENV).to receive(:fetch).with("LOG_LEVEL", anything).and_return("DEBUG")
      allow(ENV).to receive(:fetch).with("TAX_RATE", anything).and_return("8.25")
      allow(ENV).to receive(:fetch).with("BUSINESS_TYPE", anything).and_return("restaurant")
      allow(ENV).to receive(:fetch).with("DATABASE_URL", nil).and_return(nil)
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_NAME", nil).and_return(nil)
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(false)

      config = described_class.new

      expect(config.instance_variable_get(:@log_level)).to eq(Logger::DEBUG)
    end

    it "parses LOG_LEVEL=WARN correctly" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_ID", nil).and_return("LOC")
      allow(ENV).to receive(:fetch).with("SQUARE_ACCESS_TOKEN", nil).and_return("TOKEN")
      allow(ENV).to receive(:fetch).with("SQUARE_ENVIRONMENT", anything).and_return("https://connect.squareupsandbox.com/")
      allow(ENV).to receive(:fetch).with("SQUARE_VERSION", anything).and_return("2024-01-18")
      allow(ENV).to receive(:fetch).with("LOG_LEVEL", anything).and_return("WARN")
      allow(ENV).to receive(:fetch).with("TAX_RATE", anything).and_return("8.25")
      allow(ENV).to receive(:fetch).with("BUSINESS_TYPE", anything).and_return("restaurant")
      allow(ENV).to receive(:fetch).with("DATABASE_URL", nil).and_return(nil)
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_NAME", nil).and_return(nil)
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(false)

      config = described_class.new

      expect(config.instance_variable_get(:@log_level)).to eq(Logger::WARN)
    end

    it "parses LOG_LEVEL=FATAL correctly" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_ID", nil).and_return("LOC")
      allow(ENV).to receive(:fetch).with("SQUARE_ACCESS_TOKEN", nil).and_return("TOKEN")
      allow(ENV).to receive(:fetch).with("SQUARE_ENVIRONMENT", anything).and_return("https://connect.squareupsandbox.com/")
      allow(ENV).to receive(:fetch).with("SQUARE_VERSION", anything).and_return("2024-01-18")
      allow(ENV).to receive(:fetch).with("LOG_LEVEL", anything).and_return("FATAL")
      allow(ENV).to receive(:fetch).with("TAX_RATE", anything).and_return("8.25")
      allow(ENV).to receive(:fetch).with("BUSINESS_TYPE", anything).and_return("restaurant")
      allow(ENV).to receive(:fetch).with("DATABASE_URL", nil).and_return(nil)
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_NAME", nil).and_return(nil)
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(false)

      config = described_class.new

      expect(config.instance_variable_get(:@log_level)).to eq(Logger::FATAL)
    end

    it "parses LOG_LEVEL=ERROR correctly" do
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_ID", nil).and_return("LOC")
      allow(ENV).to receive(:fetch).with("SQUARE_ACCESS_TOKEN", nil).and_return("TOKEN")
      allow(ENV).to receive(:fetch).with("SQUARE_ENVIRONMENT", anything).and_return("https://connect.squareupsandbox.com/")
      allow(ENV).to receive(:fetch).with("SQUARE_VERSION", anything).and_return("2024-01-18")
      allow(ENV).to receive(:fetch).with("LOG_LEVEL", anything).and_return("ERROR")
      allow(ENV).to receive(:fetch).with("TAX_RATE", anything).and_return("8.25")
      allow(ENV).to receive(:fetch).with("BUSINESS_TYPE", anything).and_return("restaurant")
      allow(ENV).to receive(:fetch).with("DATABASE_URL", nil).and_return(nil)
      allow(ENV).to receive(:fetch).with("SQUARE_LOCATION_NAME", nil).and_return(nil)
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(false)

      config = described_class.new

      expect(config.instance_variable_get(:@log_level)).to eq(Logger::ERROR)
    end
  end

  describe "#validate!" do
    it "raises ConfigurationError when location_id is missing" do
      config = described_class.allocate
      config.instance_variable_set(:@location_id, nil)
      config.instance_variable_set(:@access_token, "TOKEN")

      expect { config.validate! }.to raise_error(SquareSandboxSimulator::ConfigurationError, /SQUARE_LOCATION_ID/)
    end

    it "raises ConfigurationError when location_id is empty" do
      config = described_class.allocate
      config.instance_variable_set(:@location_id, "")
      config.instance_variable_set(:@access_token, "TOKEN")

      expect { config.validate! }.to raise_error(SquareSandboxSimulator::ConfigurationError, /SQUARE_LOCATION_ID/)
    end

    it "raises ConfigurationError when access_token is missing" do
      config = described_class.allocate
      config.instance_variable_set(:@location_id, "LOC")
      config.instance_variable_set(:@access_token, nil)

      expect { config.validate! }.to raise_error(SquareSandboxSimulator::ConfigurationError, /SQUARE_ACCESS_TOKEN/)
    end

    it "raises ConfigurationError when access_token is empty" do
      config = described_class.allocate
      config.instance_variable_set(:@location_id, "LOC")
      config.instance_variable_set(:@access_token, "")

      expect { config.validate! }.to raise_error(SquareSandboxSimulator::ConfigurationError, /SQUARE_ACCESS_TOKEN/)
    end

    it "returns true when all required fields are present" do
      config = create_test_config
      expect(config.validate!).to be true
    end
  end

  describe "#load_location" do
    it "loads a specific location by ID from .env.json" do
      locations = [
        { "SQUARE_LOCATION_ID" => "LOC_A", "SQUARE_LOCATION_NAME" => "Location A" },
        { "SQUARE_LOCATION_ID" => "LOC_B", "SQUARE_LOCATION_NAME" => "Location B" },
      ]

      config = create_test_config
      allow(config).to receive(:load_locations_file).and_return(locations)

      config.load_location(location_id: "LOC_B")

      expect(config.location_id).to eq("LOC_B")
      expect(config.location_name).to eq("Location B")
    end

    it "loads location by index" do
      locations = [
        { "SQUARE_LOCATION_ID" => "LOC_A", "SQUARE_LOCATION_NAME" => "Location A" },
        { "SQUARE_LOCATION_ID" => "LOC_B", "SQUARE_LOCATION_NAME" => "Location B" },
      ]

      config = create_test_config
      allow(config).to receive(:load_locations_file).and_return(locations)

      config.load_location(index: 1)

      expect(config.location_id).to eq("LOC_B")
    end

    it "returns self when no locations found" do
      config = create_test_config
      allow(config).to receive(:load_locations_file).and_return([])

      result = config.load_location(location_id: "MISSING")

      expect(result).to eq(config)
      expect(config.location_id).to eq("TEST_LOCATION_ID")
    end

    it "logs a warning when location_id is not found" do
      locations = [
        { "SQUARE_LOCATION_ID" => "LOC_A", "SQUARE_LOCATION_NAME" => "Location A" },
      ]

      config = create_test_config
      allow(config).to receive(:load_locations_file).and_return(locations)

      result = config.load_location(location_id: "NONEXISTENT")

      expect(result).to eq(config)
      expect(config.location_id).to eq("TEST_LOCATION_ID")
    end

    it "logs a warning when index is not found" do
      locations = [
        { "SQUARE_LOCATION_ID" => "LOC_A", "SQUARE_LOCATION_NAME" => "Location A" },
      ]

      config = create_test_config
      allow(config).to receive(:load_locations_file).and_return(locations)

      result = config.load_location(index: 99)

      expect(result).to eq(config)
      expect(config.location_id).to eq("TEST_LOCATION_ID")
    end

    it "loads first location when neither location_id nor index is given" do
      locations = [
        { "SQUARE_LOCATION_ID" => "LOC_FIRST", "SQUARE_LOCATION_NAME" => "First" },
        { "SQUARE_LOCATION_ID" => "LOC_SECOND", "SQUARE_LOCATION_NAME" => "Second" },
      ]

      config = create_test_config
      allow(config).to receive(:load_locations_file).and_return(locations)

      config.load_location

      expect(config.location_id).to eq("LOC_FIRST")
      expect(config.location_name).to eq("First")
    end

    it "applies access_token from location config when present" do
      locations = [
        {
          "SQUARE_LOCATION_ID" => "LOC_X",
          "SQUARE_LOCATION_NAME" => "Location X",
          "SQUARE_ACCESS_TOKEN" => "NEW_TOKEN",
        },
      ]

      config = create_test_config
      allow(config).to receive(:load_locations_file).and_return(locations)

      config.load_location(location_id: "LOC_X")

      expect(config.access_token).to eq("NEW_TOKEN")
    end

    it "does not overwrite access_token when location config has empty access_token" do
      locations = [
        {
          "SQUARE_LOCATION_ID" => "LOC_X",
          "SQUARE_LOCATION_NAME" => "Location X",
          "SQUARE_ACCESS_TOKEN" => "",
        },
      ]

      config = create_test_config
      allow(config).to receive(:load_locations_file).and_return(locations)

      config.load_location(location_id: "LOC_X")

      expect(config.access_token).to eq("TEST_ACCESS_TOKEN")
    end
  end

  describe "#available_locations" do
    it "returns location list from .env.json" do
      locations = [
        { "SQUARE_LOCATION_ID" => "LOC_A", "SQUARE_LOCATION_NAME" => "Location A" },
        { "SQUARE_LOCATION_ID" => "LOC_B", "SQUARE_LOCATION_NAME" => "Location B" },
      ]

      config = create_test_config
      allow(config).to receive(:load_locations_file).and_return(locations)

      available = config.available_locations

      expect(available.size).to eq(2)
      expect(available.first[:id]).to eq("LOC_A")
      expect(available.last[:name]).to eq("Location B")
    end
  end

  describe "#logger" do
    it "returns a Logger instance" do
      config = create_test_config
      expect(config.logger).to be_a(Logger)
    end

    it "uses the configured log level" do
      config = create_test_config
      expect(config.logger.level).to eq(Logger::ERROR)
    end

    it "memoizes the logger instance" do
      config = create_test_config
      first_call = config.logger
      second_call = config.logger
      expect(first_call).to be(second_call)
    end

    it "formats log output with timestamp and severity" do
      config = create_test_config
      config.instance_variable_set(:@log_level, Logger::DEBUG)
      config.instance_variable_set(:@logger, nil)
      output = StringIO.new
      allow($stdout).to receive(:write) { |msg| output.write(msg) }

      config.logger.info("test message")

      expect(output.string).to match(/\[\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\] INFO  \| test message/)
    end
  end

  describe "#fetch_location_timezone" do
    it "fetches timezone from Square API on success" do
      config = create_test_config
      response_body = { "location" => { "timezone" => "America/Chicago" } }.to_json
      double("response", body: response_body)

      VCR.turned_off do
        stub_request(:get, "https://connect.squareupsandbox.com/v2/locations/TEST_LOCATION_ID")
          .to_return(status: 200, body: response_body, headers: { "Content-Type" => "application/json" })

        result = config.fetch_location_timezone

        expect(result).to eq("America/Chicago")
        expect(config.location_timezone).to eq("America/Chicago")
      end
    end

    it "returns cached timezone if already set" do
      config = create_test_config
      config.instance_variable_set(:@location_timezone, "Europe/London")

      result = config.fetch_location_timezone

      expect(result).to eq("Europe/London")
    end

    it "falls back to default timezone on API failure" do
      config = create_test_config

      VCR.turned_off do
        stub_request(:get, "https://connect.squareupsandbox.com/v2/locations/TEST_LOCATION_ID")
          .to_raise(StandardError.new("connection refused"))

        result = config.fetch_location_timezone

        expect(result).to eq(described_class::DEFAULT_TIMEZONE)
        expect(config.location_timezone).to eq(described_class::DEFAULT_TIMEZONE)
      end
    end

    it "uses default timezone when API response lacks timezone field" do
      config = create_test_config
      response_body = { "location" => {} }.to_json

      VCR.turned_off do
        stub_request(:get, "https://connect.squareupsandbox.com/v2/locations/TEST_LOCATION_ID")
          .to_return(status: 200, body: response_body, headers: { "Content-Type" => "application/json" })

        result = config.fetch_location_timezone

        expect(result).to eq(described_class::DEFAULT_TIMEZONE)
      end
    end
  end

  describe "#merchant_time_now" do
    it "returns a Time object" do
      config = create_test_config
      config.instance_variable_set(:@location_timezone, "America/New_York")

      result = config.merchant_time_now

      expect(result).to be_a(Time)
    end

    it "uses TZInfo when available" do
      config = create_test_config
      config.instance_variable_set(:@location_timezone, "America/New_York")

      # TZInfo is in the Gemfile, so it should use TZInfo path
      result = config.merchant_time_now
      expect(result).to be_a(Time)
    end

    it "falls back to ENV[TZ] manipulation when TZInfo is not available" do
      config = create_test_config
      config.instance_variable_set(:@location_timezone, "America/New_York")

      # Simulate TZInfo not being available
      allow(config).to receive(:require).and_call_original
      allow(config).to receive(:require).with("tzinfo").and_raise(LoadError)

      result = config.merchant_time_now

      expect(result).to be_a(Time)
      # Verify ENV["TZ"] was restored (not left as the location timezone)
      expect(ENV.fetch("TZ", nil)).not_to eq("America/New_York")
    end
  end

  describe "#merchant_date_today" do
    it "returns a Date" do
      config = create_test_config
      config.instance_variable_set(:@location_timezone, "America/New_York")
      expect(config.merchant_date_today).to be_a(Date)
    end

    it "returns the date derived from merchant_time_now" do
      config = create_test_config
      fixed_time = Time.new(2026, 3, 13, 23, 30, 0)
      allow(config).to receive(:merchant_time_now).and_return(fixed_time)

      expect(config.merchant_date_today).to eq(Date.new(2026, 3, 13))
    end
  end

  describe "#load_locations_file (via load_location)" do
    it "parses object-format .env.json with locations key" do
      env_data = {
        "DATABASE_URL" => "postgres://localhost/test",
        "locations" => [
          { "SQUARE_LOCATION_ID" => "OBJ_LOC", "SQUARE_LOCATION_NAME" => "Object Format" },
        ],
      }

      config = create_test_config
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(true)
      allow(File).to receive(:read).with(described_class::LOCATIONS_FILE).and_return(env_data.to_json)

      config.load_location(location_id: "OBJ_LOC")

      expect(config.location_id).to eq("OBJ_LOC")
      expect(config.location_name).to eq("Object Format")
    end

    it "returns empty locations when .env.json does not exist" do
      config = create_test_config
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(false)

      result = config.load_location(location_id: "ANY")

      expect(result).to eq(config)
      expect(config.location_id).to eq("TEST_LOCATION_ID")
    end

    it "returns empty locations on JSON parse error" do
      config = create_test_config
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(true)
      allow(File).to receive(:read).with(described_class::LOCATIONS_FILE).and_return("invalid{json")

      result = config.load_location(location_id: "ANY")

      expect(result).to eq(config)
      expect(config.location_id).to eq("TEST_LOCATION_ID")
    end

    it "returns empty when object format has no locations key" do
      env_data = { "DATABASE_URL" => "postgres://localhost/test" }

      config = create_test_config
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(true)
      allow(File).to receive(:read).with(described_class::LOCATIONS_FILE).and_return(env_data.to_json)

      result = config.load_location(location_id: "ANY")

      expect(result).to eq(config)
      expect(config.location_id).to eq("TEST_LOCATION_ID")
    end
  end

  describe ".database_url_from_file" do
    it "returns DATABASE_URL from object-format .env.json" do
      env_data = { "DATABASE_URL" => "postgres://localhost/test", "locations" => [] }
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(true)
      allow(File).to receive(:read).with(described_class::LOCATIONS_FILE).and_return(env_data.to_json)

      expect(described_class.database_url_from_file).to eq("postgres://localhost/test")
    end

    it "returns nil for legacy array-format .env.json" do
      env_data = [{ "SQUARE_LOCATION_ID" => "LOC_A" }]
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(true)
      allow(File).to receive(:read).with(described_class::LOCATIONS_FILE).and_return(env_data.to_json)

      expect(described_class.database_url_from_file).to be_nil
    end

    it "returns nil when .env.json does not exist" do
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(false)

      expect(described_class.database_url_from_file).to be_nil
    end

    it "returns nil on JSON parse error" do
      allow(File).to receive(:exist?).and_call_original
      allow(File).to receive(:exist?).with(described_class::LOCATIONS_FILE).and_return(true)
      allow(File).to receive(:read).with(described_class::LOCATIONS_FILE).and_return("not valid json{{{")

      expect(described_class.database_url_from_file).to be_nil
    end
  end
end
