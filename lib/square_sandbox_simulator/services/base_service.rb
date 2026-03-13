# frozen_string_literal: true

module SquareSandboxSimulator
  module Services
    # Base service for all Square API interactions
    # Provides HTTP client, logging, idempotency, and error handling
    class BaseService
      attr_reader :config, :logger

      def initialize(config: nil)
        @config = config || SquareSandboxSimulator.configuration
        @config.validate!
        @logger = @config.logger
      end

      protected

      # Make HTTP request to Square API
      #
      # Every call is audit-logged to the `api_requests` table when a
      # database connection is available.  If no DB is connected the
      # request still executes normally -- audit logging is a no-op.
      #
      # @param method [Symbol] HTTP method (:get, :post, :put, :delete)
      # @param path [String] API endpoint path (e.g. "catalog/list")
      # @param payload [Hash, nil] Request body for POST/PUT
      # @param params [Hash, nil] Query parameters
      # @param resource_type [String, nil] Logical resource (e.g. "CatalogObject")
      # @param resource_id [String, nil] Square resource ID
      # @return [Hash, nil] Parsed JSON response
      def request(method, path, payload: nil, params: nil, resource_type: nil, resource_id: nil)
        url = build_url(path, params)

        # Inject idempotency key for POST requests
        payload = inject_idempotency_key(payload) if method == :post && payload.is_a?(Hash)

        log_request(method, url, payload)
        start_time = Time.now

        response = execute_request(method, url, payload)

        duration_ms = ((Time.now - start_time) * 1000).round
        log_response(response, duration_ms)

        parsed = parse_response(response)

        audit_api_request(
          http_method: method.to_s.upcase,
          url: url,
          request_payload: payload,
          response_status: response.code,
          response_payload: parsed,
          duration_ms: duration_ms,
          resource_type: resource_type,
          resource_id: resource_id,
        )

        parsed
      rescue RestClient::ExceptionWithResponse => e
        duration_ms = ((Time.now - start_time) * 1000).round if start_time

        audit_api_request(
          http_method: method.to_s.upcase,
          url: url,
          request_payload: payload,
          response_status: e.http_code,
          response_payload: begin
            JSON.parse(e.response.body)
          rescue StandardError
            nil
          end,
          duration_ms: duration_ms,
          error_message: "HTTP #{e.http_code}: #{e.message}",
          resource_type: resource_type,
          resource_id: resource_id,
        )

        handle_api_error(e)
      rescue StandardError => e
        duration_ms = ((Time.now - start_time) * 1000).round if start_time

        audit_api_request(
          http_method: method.to_s.upcase,
          url: url,
          request_payload: payload,
          duration_ms: duration_ms,
          error_message: e.message,
          resource_type: resource_type,
          resource_id: resource_id,
        )

        logger.error "Request failed: #{e.message}"
        raise ApiError, e.message
      end

      # Build endpoint path for Square v2 API
      #
      # @param path [String] Relative path (e.g. "catalog/list")
      # @return [String] Full endpoint path (e.g. "v2/catalog/list")
      def endpoint(path)
        "v2/#{path}"
      end

      private

      def headers
        {
          "Authorization" => "Bearer #{config.access_token}",
          "Content-Type" => "application/json",
          "Accept" => "application/json",
          "Square-Version" => config.square_version,
        }
      end

      def build_url(path, params = nil)
        base = path.start_with?("http") ? path : "#{config.environment}v2/#{path}"
        return base unless params&.any?

        uri = URI(base)
        uri.query = URI.encode_www_form(params)
        uri.to_s
      end

      def execute_request(method, url, payload)
        case method
        when :get    then RestClient.get(url, headers)
        when :post   then RestClient.post(url, payload&.to_json, headers)
        when :put    then RestClient.put(url, payload&.to_json, headers)
        when :delete then RestClient.delete(url, headers)
        else raise ArgumentError, "Unsupported HTTP method: #{method}"
        end
      end

      def parse_response(response)
        return nil if response.body.nil? || response.body.empty?

        JSON.parse(response.body)
      rescue JSON::ParserError => e
        logger.error "Failed to parse response: #{e.message}"
        raise ApiError, "Invalid JSON response"
      end

      # Inject idempotency_key into POST payloads if not already present
      def inject_idempotency_key(payload)
        return payload unless payload.is_a?(Hash)
        return payload if payload.key?("idempotency_key")

        payload.merge("idempotency_key" => SecureRandom.uuid)
      end

      def handle_api_error(error)
        body = begin
          JSON.parse(error.response.body)
        rescue StandardError
          { "errors" => [{ "detail" => error.response.body }] }
        end

        errors = body["errors"] || []
        detail = errors.map { |e| e["detail"] }.compact.join("; ")
        detail = error.response.body if detail.empty?

        logger.error "API Error (#{error.http_code}): #{body}"
        raise ApiError, "HTTP #{error.http_code}: #{detail}"
      end

      def log_request(method, url, payload)
        logger.debug "-> #{method.to_s.upcase} #{url}"
        logger.debug "  Payload: #{payload.inspect}" if payload
      end

      def log_response(response, duration_ms)
        logger.debug "<- #{response.code} (#{duration_ms}ms)"
      end

      # Persist an API request record for audit trail.
      # Silently no-ops when DB is not connected.
      def audit_api_request(http_method:, url:, request_payload: nil, response_status: nil, response_payload: nil, duration_ms: nil,
                            error_message: nil, resource_type: nil, resource_id: nil)
        return unless Database.connected?

        attrs = {
          http_method: http_method,
          url: url,
          request_payload: request_payload || {},
          response_payload: response_payload || {},
          response_status: response_status,
          duration_ms: duration_ms,
          error_message: error_message,
          resource_type: resource_type,
          resource_id: resource_id,
        }

        # Tag with the current location when the column exists
        if config&.location_id.present? && Models::ApiRequest.column_names.include?("square_location_id")
          attrs[:square_location_id] = config.location_id
        end

        Models::ApiRequest.create!(attrs)
      rescue StandardError => e
        logger.debug "Audit logging failed: #{e.message}"
      end

      # ============================================
      # STANDARDIZED ERROR HANDLING HELPERS
      # ============================================

      # Execute a block with API error fallback
      # @param fallback [Object] Value to return on error
      # @param log_level [Symbol] Log level for error (:debug, :warn, :error)
      # @param reraise_on [Array<Integer>] HTTP codes to reraise instead of fallback
      # @yield Block to execute
      # @return [Object] Block result or fallback
      def with_api_fallback(fallback: nil, log_level: :debug, reraise_on: [])
        yield
      rescue ApiError => e
        # Reraise if it's a critical error code
        raise if reraise_on.any? { |code| e.message.include?("HTTP #{code}") }

        logger.send(log_level, "API error (using fallback): #{e.message}")
        fallback
      rescue StandardError => e
        logger.send(log_level, "Error (using fallback): #{e.message}")
        fallback
      end

      # Execute a block, handling sandbox limitations (405 errors)
      # @param simulated_response [Object] Response to return if sandbox doesn't support the operation
      # @yield Block to execute
      # @return [Object] Block result or simulated response
      def with_sandbox_fallback(simulated_response: nil)
        yield
      rescue ApiError => e
        raise unless e.message.include?("405")

        logger.warn "Operation not supported in sandbox environment"
        simulated_response
      end

      # Safe getter for nested hash values with logging
      # @param hash [Hash] The hash to extract from
      # @param keys [Array] Keys to dig into
      # @param default [Object] Default value if not found
      # @return [Object] The value or default
      def safe_dig(hash, *keys, default: nil)
        return default if hash.nil?

        hash.dig(*keys) || default
      rescue StandardError
        default
      end
    end
  end
end
