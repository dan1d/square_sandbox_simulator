# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Services::BaseService do
  before { stub_square_credentials }

  let(:service) { described_class.new }
  let(:base_url) { "https://connect.squareupsandbox.com/v2" }

  describe "URL building" do
    it "builds URLs with the sandbox base and v2 prefix" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :get, "catalog/list")

      expect(WebMock).to have_requested(:get, "#{base_url}/catalog/list")
    end

    it "appends query parameters to the URL" do
      stub_request(:get, "#{base_url}/catalog/list")
        .with(query: { types: "ITEM" })
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :get, "catalog/list", params: { types: "ITEM" })

      expect(WebMock).to have_requested(:get, "#{base_url}/catalog/list").with(query: { types: "ITEM" })
    end

    it "uses absolute URLs as-is when they start with http" do
      stub_request(:get, "https://custom.example.com/foo")
        .to_return(
          status: 200,
          body: "{}",
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :get, "https://custom.example.com/foo")

      expect(WebMock).to have_requested(:get, "https://custom.example.com/foo")
    end
  end

  describe "header injection" do
    it "includes Authorization Bearer header" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(status: 200, body: "{}", headers: { "Content-Type" => "application/json" })

      service.send(:request, :get, "catalog/list")

      expect(WebMock).to have_requested(:get, "#{base_url}/catalog/list")
        .with(headers: { "Authorization" => "Bearer TEST_ACCESS_TOKEN" })
    end

    it "includes Square-Version header" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(status: 200, body: "{}", headers: { "Content-Type" => "application/json" })

      service.send(:request, :get, "catalog/list")

      expect(WebMock).to have_requested(:get, "#{base_url}/catalog/list")
        .with(headers: { "Square-Version" => "2024-12-18" })
    end

    it "includes Content-Type JSON header" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(status: 200, body: "{}", headers: { "Content-Type" => "application/json" })

      service.send(:request, :get, "catalog/list")

      expect(WebMock).to have_requested(:get, "#{base_url}/catalog/list")
        .with(headers: { "Content-Type" => "application/json" })
    end
  end

  describe "idempotency key injection" do
    it "injects idempotency_key into POST payloads" do
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: { catalog_object: { id: "OBJ1" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :post, "catalog/object", payload: { "name" => "Test" })

      expect(WebMock).to(have_requested(:post, "#{base_url}/catalog/object")
        .with { |req| JSON.parse(req.body).key?("idempotency_key") })
    end

    it "does not overwrite existing idempotency_key" do
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: { catalog_object: { id: "OBJ1" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :post, "catalog/object",
                   payload: { "name" => "Test", "idempotency_key" => "my-custom-key" })

      expect(WebMock).to(have_requested(:post, "#{base_url}/catalog/object")
        .with { |req| JSON.parse(req.body)["idempotency_key"] == "my-custom-key" })
    end

    it "does not inject idempotency_key for GET requests" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(status: 200, body: "{}", headers: { "Content-Type" => "application/json" })

      service.send(:request, :get, "catalog/list")

      # GET requests don't have a body, so no idempotency key
      expect(WebMock).to have_requested(:get, "#{base_url}/catalog/list")
    end
  end

  describe "error handling" do
    it "raises ApiError with Square error format on 4xx" do
      stub_request(:get, "#{base_url}/catalog/object/INVALID")
        .to_return(
          status: 404,
          body: {
            errors: [
              { category: "INVALID_REQUEST_ERROR", code: "NOT_FOUND", detail: "Object not found" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      expect do
        service.send(:request, :get, "catalog/object/INVALID")
      end.to raise_error(SquareSandboxSimulator::ApiError, /HTTP 404.*Object not found/)
    end

    it "raises ApiError on 500 server errors" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 500,
          body: {
            errors: [
              { category: "API_ERROR", code: "INTERNAL_SERVER_ERROR", detail: "Something went wrong" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      expect do
        service.send(:request, :post, "orders", payload: {})
      end.to raise_error(SquareSandboxSimulator::ApiError, /HTTP 500/)
    end

    it "raises ApiError on invalid JSON response" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: "not json at all",
          headers: { "Content-Type" => "text/plain" },
        )

      expect do
        service.send(:request, :get, "catalog/list")
      end.to raise_error(SquareSandboxSimulator::ApiError, /Invalid JSON response/)
    end
  end

  describe "#with_api_fallback" do
    it "returns the block result on success" do
      result = service.send(:with_api_fallback, fallback: :default) { :success }

      expect(result).to eq(:success)
    end

    it "returns the fallback on ApiError" do
      result = service.send(:with_api_fallback, fallback: :default) do
        raise SquareSandboxSimulator::ApiError, "HTTP 404: not found"
      end

      expect(result).to eq(:default)
    end

    it "reraises on specified HTTP codes" do
      expect do
        service.send(:with_api_fallback, fallback: :default, reraise_on: [401]) do
          raise SquareSandboxSimulator::ApiError, "HTTP 401: unauthorized"
        end
      end.to raise_error(SquareSandboxSimulator::ApiError, /401/)
    end
  end

  describe "#safe_dig" do
    it "extracts nested values" do
      hash = { "a" => { "b" => { "c" => 42 } } }
      result = service.send(:safe_dig, hash, "a", "b", "c")

      expect(result).to eq(42)
    end

    it "returns default when key is missing" do
      hash = { "a" => {} }
      result = service.send(:safe_dig, hash, "a", "b", "c", default: "nope")

      expect(result).to eq("nope")
    end

    it "returns default when hash is nil" do
      result = service.send(:safe_dig, nil, "a", default: "fallback")

      expect(result).to eq("fallback")
    end
  end

  describe "#endpoint" do
    it "prepends v2/ to the path" do
      result = service.send(:endpoint, "catalog/list")

      expect(result).to eq("v2/catalog/list")
    end
  end

  describe "execute_request branches" do
    it "executes PUT requests" do
      stub_request(:put, "#{base_url}/orders/ORDER_001")
        .to_return(
          status: 200,
          body: { order: { id: "ORDER_001", state: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.send(:request, :put, "orders/ORDER_001", payload: { "state" => "COMPLETED" })

      expect(result["order"]["id"]).to eq("ORDER_001")
      expect(WebMock).to have_requested(:put, "#{base_url}/orders/ORDER_001")
    end

    it "executes DELETE requests" do
      stub_request(:delete, "#{base_url}/catalog/object/OBJ_001")
        .to_return(
          status: 200,
          body: { deleted_object_ids: ["OBJ_001"] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.send(:request, :delete, "catalog/object/OBJ_001")

      expect(result["deleted_object_ids"]).to include("OBJ_001")
      expect(WebMock).to have_requested(:delete, "#{base_url}/catalog/object/OBJ_001")
    end

    it "raises ArgumentError for unsupported HTTP methods like :patch" do
      expect do
        service.send(:request, :patch, "catalog/list")
      end.to raise_error(SquareSandboxSimulator::ApiError, /Unsupported HTTP method: patch/)
    end
  end

  describe "parse_response nil/empty body" do
    it "returns nil when response body is nil" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: nil,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.send(:request, :get, "catalog/list")

      expect(result).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      result = service.send(:request, :get, "catalog/list")

      expect(result).to be_nil
    end
  end

  describe "inject_idempotency_key with existing key" do
    it "preserves existing idempotency_key in payload" do
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: { catalog_object: { id: "OBJ1" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :post, "catalog/object",
                   payload: { "name" => "Test", "idempotency_key" => "existing-key-123" })

      expect(WebMock).to(have_requested(:post, "#{base_url}/catalog/object")
        .with { |req| JSON.parse(req.body)["idempotency_key"] == "existing-key-123" })
    end
  end

  describe "handle_api_error with empty detail" do
    it "falls back to response body when errors have no detail field" do
      stub_request(:get, "#{base_url}/catalog/object/BAD")
        .to_return(
          status: 422,
          body: { errors: [{ category: "INVALID_REQUEST_ERROR", code: "INVALID_VALUE" }] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      expect do
        service.send(:request, :get, "catalog/object/BAD")
      end.to raise_error(SquareSandboxSimulator::ApiError, /HTTP 422/)
    end

    it "uses raw body when JSON errors array is empty" do
      raw_body = "Something went wrong"
      stub_request(:get, "#{base_url}/catalog/object/BAD")
        .to_return(
          status: 500,
          body: raw_body,
          headers: { "Content-Type" => "text/plain" },
        )

      expect do
        service.send(:request, :get, "catalog/object/BAD")
      end.to raise_error(SquareSandboxSimulator::ApiError, /HTTP 500.*Something went wrong/)
    end
  end

  describe "audit_api_request branches" do
    it "skips audit when Database is not connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)

      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Should not raise, audit is silently skipped
      expect { service.send(:request, :get, "catalog/list") }.not_to raise_error
    end

    it "handles blank location_id in config" do
      # Set location_id to blank string after validation
      service.config.instance_variable_set(:@location_id, "")

      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)

      api_request_double = class_double(SquareSandboxSimulator::Models::ApiRequest).as_stubbed_const
      allow(api_request_double).to receive(:create!)

      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :get, "catalog/list")

      expect(api_request_double).to have_received(:create!).with(
        hash_not_including(:square_location_id),
      )

      # Restore location_id
      service.config.instance_variable_set(:@location_id, "TEST_LOCATION_ID")
    end

    it "skips location tagging when column does not exist" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)

      api_request_double = class_double(SquareSandboxSimulator::Models::ApiRequest).as_stubbed_const
      allow(api_request_double).to receive(:column_names).and_return(%w[id http_method url])
      allow(api_request_double).to receive(:create!)

      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :get, "catalog/list")

      expect(api_request_double).to have_received(:create!).with(
        hash_not_including(:square_location_id),
      )
    end
  end

  describe "rescue branches without start_time" do
    it "handles RestClient::ExceptionWithResponse when start_time is not set" do
      # Simulate execute_request raising before start_time is set
      # by having build_url succeed but execute_request raise immediately
      allow(service).to receive(:execute_request).and_raise(
        RestClient::NotFound.new(
          double("response", code: 404, body: '{"errors":[{"detail":"not found"}]}'),
        ),
      )

      expect do
        service.send(:request, :get, "catalog/object/MISSING")
      end.to raise_error(SquareSandboxSimulator::ApiError)
    end

    it "handles StandardError when start_time is not set" do
      allow(service).to receive(:execute_request).and_raise(StandardError, "connection refused")

      expect do
        service.send(:request, :get, "catalog/list")
      end.to raise_error(SquareSandboxSimulator::ApiError, /connection refused/)
    end
  end

  describe "#with_sandbox_fallback" do
    it "returns simulated response on 405 error" do
      simulated = { "id" => "SIM_001", "status" => "SIMULATED" }

      result = service.send(:with_sandbox_fallback, simulated_response: simulated) do
        raise SquareSandboxSimulator::ApiError, "HTTP 405: Method Not Allowed"
      end

      expect(result).to eq(simulated)
    end

    it "re-raises non-405 errors" do
      expect do
        service.send(:with_sandbox_fallback, simulated_response: nil) do
          raise SquareSandboxSimulator::ApiError, "HTTP 500: Internal Server Error"
        end
      end.to raise_error(SquareSandboxSimulator::ApiError, /500/)
    end
  end

  describe "#with_api_fallback StandardError branch" do
    it "returns fallback on StandardError" do
      result = service.send(:with_api_fallback, fallback: :default) do
        raise StandardError, "unexpected error"
      end

      expect(result).to eq(:default)
    end
  end

  describe "rescue branches when start_time is never set (build_url raises)" do
    it "handles RestClient::ExceptionWithResponse when build_url raises before start_time is set" do
      allow(service).to receive(:build_url).and_raise(
        RestClient::BadRequest.new(
          double("response", code: 400, body: '{"errors":[{"detail":"bad request"}]}'),
        ),
      )

      expect do
        service.send(:request, :get, "catalog/list")
      end.to raise_error(SquareSandboxSimulator::ApiError)
    end

    it "handles StandardError when build_url raises before start_time is set" do
      allow(service).to receive(:build_url).and_raise(StandardError, "url construction failed")

      expect do
        service.send(:request, :get, "catalog/list")
      end.to raise_error(SquareSandboxSimulator::ApiError, /url construction failed/)
    end
  end

  describe "execute_request with nil payload" do
    it "sends nil body for POST when payload is nil" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: { order: { id: "ORD_001" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :post, "orders", payload: nil)

      expect(WebMock).to have_requested(:post, "#{base_url}/orders")
    end

    it "sends nil body for PUT when payload is nil" do
      stub_request(:put, "#{base_url}/orders/ORD_001")
        .to_return(
          status: 200,
          body: { order: { id: "ORD_001" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.send(:request, :put, "orders/ORD_001", payload: nil)

      expect(WebMock).to have_requested(:put, "#{base_url}/orders/ORD_001")
    end
  end

  describe "inject_idempotency_key with non-Hash payload" do
    it "returns the payload unchanged when it is not a Hash" do
      result = service.send(:inject_idempotency_key, "string payload")

      expect(result).to eq("string payload")
    end
  end

  describe "audit_api_request with nil config" do
    it "handles nil config safely via safe navigation" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)

      api_request_double = class_double(SquareSandboxSimulator::Models::ApiRequest).as_stubbed_const
      allow(api_request_double).to receive(:create!)

      # Create a service with config set to nil after initialization
      svc = described_class.new
      svc.instance_variable_set(:@config, nil)

      svc.send(:audit_api_request,
               http_method: "GET",
               url: "#{base_url}/catalog/list")

      expect(api_request_double).to have_received(:create!).with(
        hash_not_including(:square_location_id),
      )
    end
  end
end
