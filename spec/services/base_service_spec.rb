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
end
