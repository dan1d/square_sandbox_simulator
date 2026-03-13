# frozen_string_literal: true

module SquareSandboxSimulator
  class Configuration
    attr_accessor :location_id, :location_name, :access_token, :environment, :square_version,
                  :log_level, :tax_rate, :business_type, :database_url, :location_timezone

    # Default timezone if not fetched from Square
    DEFAULT_TIMEZONE = "America/Los_Angeles"

    # Path to locations JSON file
    LOCATIONS_FILE = File.join(File.dirname(__FILE__), "..", "..", ".env.json")

    def initialize
      @location_id      = ENV.fetch("SQUARE_LOCATION_ID", nil)
      @location_name    = ENV.fetch("SQUARE_LOCATION_NAME", nil)
      @access_token     = ENV.fetch("SQUARE_ACCESS_TOKEN", nil)
      @environment      = normalize_url(ENV.fetch("SQUARE_ENVIRONMENT", "https://connect.squareupsandbox.com/"))
      @square_version   = ENV.fetch("SQUARE_VERSION", "2024-01-18")
      @log_level        = parse_log_level(ENV.fetch("LOG_LEVEL", "INFO"))
      @tax_rate         = ENV.fetch("TAX_RATE", "8.25").to_f
      @business_type    = ENV.fetch("BUSINESS_TYPE", "restaurant").to_sym
      @database_url     = ENV.fetch("DATABASE_URL", nil)

      # Load from .env.json if location_id not set in ENV
      load_from_locations_file if @location_id.nil? || @location_id.empty?
    end

    # Load configuration for a specific location from .env.json
    #
    # @param location_id [String, nil] Location ID to load (nil for first location)
    # @param index [Integer, nil] Index of location in the list (0-based)
    # @return [self]
    def load_location(location_id: nil, index: nil)
      locations = load_locations_file
      return self if locations.empty?

      location = if location_id
                   locations.find { |l| l["SQUARE_LOCATION_ID"] == location_id }
                 elsif index
                   locations[index]
                 else
                   locations.first
                 end

      if location
        apply_location_config(location)
        logger.info "Loaded location: #{@location_name} (#{@location_id})"
      else
        logger.warn "Location not found: #{location_id || "index #{index}"}"
      end

      self
    end

    # List all available locations from .env.json
    #
    # @return [Array<Hash>] Array of location configs
    def available_locations
      load_locations_file.map do |l|
        {
          id: l["SQUARE_LOCATION_ID"],
          name: l["SQUARE_LOCATION_NAME"],
        }
      end
    end

    def validate!
      raise ConfigurationError, "SQUARE_LOCATION_ID is required" if location_id.nil? || location_id.empty?
      raise ConfigurationError, "SQUARE_ACCESS_TOKEN is required" if access_token.nil? || access_token.empty?

      true
    end

    def logger
      @logger ||= Logger.new($stdout).tap do |log|
        log.level = @log_level
        log.formatter = proc do |severity, datetime, _progname, msg|
          timestamp = datetime.strftime("%Y-%m-%d %H:%M:%S")
          "[#{timestamp}] #{severity.ljust(5)} | #{msg}\n"
        end
      end
    end

    # Fetch location timezone from Square API
    # @return [String] IANA timezone identifier (e.g., "America/Los_Angeles")
    def fetch_location_timezone
      return @location_timezone if @location_timezone

      require "rest-client"
      require "json"

      url = "#{environment}v2/locations/#{location_id}"
      response = RestClient.get(url, {
                                  Authorization: "Bearer #{access_token}",
                                  "Square-Version": square_version,
                                  "Content-Type": "application/json",
                                })
      data = JSON.parse(response.body)

      @location_timezone = data.dig("location", "timezone") || DEFAULT_TIMEZONE
      logger.info "Location timezone: #{@location_timezone}"
      @location_timezone
    rescue StandardError => e
      logger.warn "Failed to fetch location timezone: #{e.message}. Using default: #{DEFAULT_TIMEZONE}"
      @location_timezone = DEFAULT_TIMEZONE
    end

    # Get current time in location's timezone
    # @return [Time] Current time in location timezone
    def merchant_time_now
      require "time"
      tz = fetch_location_timezone
      begin
        require "tzinfo"
        TZInfo::Timezone.get(tz).now
      rescue LoadError
        old_tz = ENV.fetch("TZ", nil)
        ENV["TZ"] = tz
        time = Time.now
        ENV["TZ"] = old_tz
        time
      end
    end

    # Get today's date in location's timezone
    # @return [Date] Today's date in location timezone
    def merchant_date_today
      merchant_time_now.to_date
    end

    private

    def load_from_locations_file
      locations = load_locations_file
      return if locations.empty?

      # Use first location by default
      apply_location_config(locations.first)
    end

    # Parse .env.json, supporting both the legacy array format and the
    # new object format: { "DATABASE_URL": "...", "locations": [...] }
    def load_locations_file
      return [] unless File.exist?(LOCATIONS_FILE)

      data = JSON.parse(File.read(LOCATIONS_FILE))
      return data if data.is_a?(Array) # legacy format

      # New object format -- extract locations list
      data.fetch("locations", [])
    rescue JSON::ParserError => e
      warn "Failed to parse #{LOCATIONS_FILE}: #{e.message}"
      []
    end

    # Read the top-level DATABASE_URL from .env.json (new object format only).
    # Returns nil when the file uses the legacy array format or has no key.
    #
    # @return [String, nil] The DATABASE_URL or nil
    def self.database_url_from_file
      return nil unless File.exist?(LOCATIONS_FILE)

      data = JSON.parse(File.read(LOCATIONS_FILE))
      return nil if data.is_a?(Array)

      data["DATABASE_URL"]
    rescue JSON::ParserError
      nil
    end

    def apply_location_config(location)
      @location_id   = location["SQUARE_LOCATION_ID"]
      @location_name = location["SQUARE_LOCATION_NAME"]
      @access_token  = location["SQUARE_ACCESS_TOKEN"] unless location["SQUARE_ACCESS_TOKEN"].to_s.empty?
    end

    def normalize_url(url)
      url = url.strip
      url.end_with?("/") ? url : "#{url}/"
    end

    def parse_log_level(level)
      case level.to_s.upcase
      when "DEBUG" then Logger::DEBUG
      when "WARN"  then Logger::WARN
      when "ERROR" then Logger::ERROR
      when "FATAL" then Logger::FATAL
      else Logger::INFO # default for "INFO" and unrecognized levels
      end
    end
  end
end
