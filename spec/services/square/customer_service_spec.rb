# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Services::Square::CustomerService do
  before { stub_square_credentials }

  let(:service) { described_class.new }
  let(:base_url) { "https://connect.squareupsandbox.com/v2" }

  describe "#create_customer" do
    it "creates a customer with name" do
      stub_request(:post, "#{base_url}/customers")
        .with do |req|
          body = JSON.parse(req.body)
          body["given_name"] == "John" && body["family_name"] == "Smith"
        end
        .to_return(
          status: 200,
          body: {
            customer: {
              id: "CUST_001",
              given_name: "John",
              family_name: "Smith",
              created_at: "2024-01-01T00:00:00Z",
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      customer = service.create_customer(given_name: "John", family_name: "Smith")

      expect(customer["id"]).to eq("CUST_001")
      expect(customer["given_name"]).to eq("John")
      expect(customer["family_name"]).to eq("Smith")
    end

    it "includes email when provided" do
      stub_request(:post, "#{base_url}/customers")
        .with do |req|
          body = JSON.parse(req.body)
          body["email_address"] == "john@example.com"
        end
        .to_return(
          status: 200,
          body: {
            customer: {
              id: "CUST_002",
              given_name: "John",
              family_name: "Smith",
              email_address: "john@example.com",
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      customer = service.create_customer(
        given_name: "John", family_name: "Smith", email: "john@example.com",
      )

      expect(customer["email_address"]).to eq("john@example.com")
    end

    it "includes phone when provided" do
      stub_request(:post, "#{base_url}/customers")
        .with do |req|
          body = JSON.parse(req.body)
          body["phone_number"] == "+15551234567"
        end
        .to_return(
          status: 200,
          body: {
            customer: {
              id: "CUST_003",
              given_name: "Jane",
              family_name: "Doe",
              phone_number: "+15551234567",
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      customer = service.create_customer(
        given_name: "Jane", family_name: "Doe", phone: "+15551234567",
      )

      expect(customer["phone_number"]).to eq("+15551234567")
    end

    it "includes idempotency_key in the request" do
      stub_request(:post, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customer: { id: "CUST_004" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.create_customer(given_name: "Test", family_name: "User")

      expect(WebMock).to(have_requested(:post, "#{base_url}/customers")
        .with { |req| JSON.parse(req.body).key?("idempotency_key") })
    end
  end

  describe "#list_customers" do
    it "lists all customers" do
      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: {
            customers: [
              { id: "CUST_001", given_name: "John", family_name: "Smith" },
              { id: "CUST_002", given_name: "Jane", family_name: "Doe" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      customers = service.list_customers

      expect(customers.size).to eq(2)
      expect(customers.first["given_name"]).to eq("John")
    end

    it "returns empty array when no customers exist" do
      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      customers = service.list_customers

      expect(customers).to eq([])
    end
  end

  describe "#get_customer" do
    it "fetches a single customer" do
      stub_request(:get, "#{base_url}/customers/CUST_001")
        .to_return(
          status: 200,
          body: {
            customer: {
              id: "CUST_001",
              given_name: "John",
              family_name: "Smith",
              email_address: "john@example.com",
              phone_number: "+15551000001",
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      customer = service.get_customer("CUST_001")

      expect(customer["id"]).to eq("CUST_001")
      expect(customer["email_address"]).to eq("john@example.com")
    end

    it "raises ApiError when customer not found" do
      stub_request(:get, "#{base_url}/customers/NONEXISTENT")
        .to_return(
          status: 404,
          body: {
            errors: [
              { category: "INVALID_REQUEST_ERROR", code: "NOT_FOUND", detail: "Customer not found" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      expect do
        service.get_customer("NONEXISTENT")
      end.to raise_error(SquareSandboxSimulator::ApiError, /404/)
    end
  end

  describe "#ensure_customers" do
    it "returns existing customers when count is already met" do
      existing = Array.new(20) do |i|
        { "id" => "CUST_#{i}", "given_name" => "User#{i}" }
      end

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: existing }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.ensure_customers(count: 20)

      expect(result.size).to eq(20)
      # Should not have made any POST requests
      expect(WebMock).not_to have_requested(:post, "#{base_url}/customers")
    end

    it "creates missing customers to reach the target count" do
      existing = [
        { "id" => "CUST_001", "given_name" => "John", "family_name" => "Smith" },
      ]

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: existing }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customer: { id: "CUST_NEW", given_name: "Jane", family_name: "Doe" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.ensure_customers(count: 3)

      # 1 existing + 2 new
      expect(result.size).to eq(3)
      expect(WebMock).to have_requested(:post, "#{base_url}/customers").times(2)
    end

    it "uses deterministic names from DEFAULT_CUSTOMERS" do
      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/customers")
        .with do |req|
          body = JSON.parse(req.body)
          body["given_name"] == "John" && body["family_name"] == "Smith"
        end
        .to_return(
          status: 200,
          body: { customer: { id: "CUST_001", given_name: "John", family_name: "Smith" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub remaining customer creates
      stub_request(:post, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customer: { id: "CUST_GEN", given_name: "Generic" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.ensure_customers(count: 1)

      # First customer should be John Smith from defaults
      expect(WebMock).to have_requested(:post, "#{base_url}/customers")
        .with { |req|
          body = JSON.parse(req.body)
          body["given_name"] == "John"
        }.at_least_once
    end
  end

  describe "#create_customer with nil response" do
    it "returns nil when response has no customer key" do
      stub_request(:post, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      customer = service.create_customer(given_name: "Test", family_name: "User")

      expect(customer).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:post, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      customer = service.create_customer(given_name: "Test", family_name: "User")

      expect(customer).to be_nil
    end
  end

  describe "#list_customers with nil response" do
    it "returns empty array when response is nil (empty body)" do
      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      customers = service.list_customers

      expect(customers).to eq([])
    end
  end

  describe "#get_customer with nil response" do
    it "returns nil when response has no customer key" do
      stub_request(:get, "#{base_url}/customers/CUST_EMPTY")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      customer = service.get_customer("CUST_EMPTY")

      expect(customer).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:get, "#{base_url}/customers/CUST_NIL")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      customer = service.get_customer("CUST_NIL")

      expect(customer).to be_nil
    end
  end

  describe "#ensure_customers with Faker fallback" do
    it "uses Faker for customers beyond DEFAULT_CUSTOMERS list" do
      existing = Array.new(20) do |i|
        { "id" => "CUST_#{i}", "given_name" => "Existing#{i}" }
      end

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: existing }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customer: { id: "CUST_FAKER", given_name: "Faker" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.ensure_customers(count: 21)

      expect(result.size).to eq(21)
      expect(WebMock).to have_requested(:post, "#{base_url}/customers").once
    end
  end

  describe "#ensure_customers when create_customer returns nil" do
    it "skips nil customers and does not add them to the result" do
      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # create_customer returns nil (no "customer" key in response)
      stub_request(:post, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.ensure_customers(count: 2)

      # 0 existing + 0 successful creates (all nil)
      expect(result).to eq([])
      expect(WebMock).to have_requested(:post, "#{base_url}/customers").times(2)
    end
  end

  describe "#delete_customer" do
    it "deletes a customer" do
      stub_request(:delete, "#{base_url}/customers/CUST_001")
        .to_return(
          status: 200,
          body: "{}",
          headers: { "Content-Type" => "application/json" },
        )

      service.delete_customer("CUST_001")

      expect(WebMock).to have_requested(:delete, "#{base_url}/customers/CUST_001")
    end
  end
end
