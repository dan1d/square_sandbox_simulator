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

    it "raises ConfigurationError when access_token is missing" do
      config = described_class.allocate
      config.instance_variable_set(:@location_id, "LOC")
      config.instance_variable_set(:@access_token, nil)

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
        { "SQUARE_LOCATION_ID" => "LOC_B", "SQUARE_LOCATION_NAME" => "Location B" }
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
        { "SQUARE_LOCATION_ID" => "LOC_B", "SQUARE_LOCATION_NAME" => "Location B" }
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
        { "SQUARE_LOCATION_ID" => "LOC_B", "SQUARE_LOCATION_NAME" => "Location B" }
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
  end

  describe "#merchant_date_today" do
    it "returns a Date" do
      config = create_test_config
      config.instance_variable_set(:@location_timezone, "America/New_York")
      expect(config.merchant_date_today).to be_a(Date)
    end
  end
end
