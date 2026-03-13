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
