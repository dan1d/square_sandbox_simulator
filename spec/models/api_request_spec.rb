# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Models::ApiRequest, :db do
  describe "validations" do
    it "requires http_method" do
      req = build(:api_request, http_method: nil)
      expect(req).not_to be_valid
      expect(req.errors[:http_method]).to include("can't be blank")
    end

    it "requires url" do
      req = build(:api_request, url: nil)
      expect(req).not_to be_valid
      expect(req.errors[:url]).to include("can't be blank")
    end

    it "creates a valid api_request with defaults" do
      req = create(:api_request)
      expect(req).to be_persisted
      expect(req.http_method).to eq("GET")
      expect(req.response_status).to eq(200)
    end
  end

  describe "scopes" do
    before do
      create(:api_request, :get, url: "https://connect.squareupsandbox.com/v2/locations/LOC1/orders")
      create(:api_request, :post, url: "https://connect.squareupsandbox.com/v2/locations/LOC1/orders")
      create(:api_request, :error, url: "https://connect.squareupsandbox.com/v2/locations/LOC2/orders")
      create(:api_request, :get, url: "https://connect.squareupsandbox.com/v2/payments", created_at: 2.days.ago)
    end

    it ".today returns today's requests" do
      expect(described_class.today.count).to eq(3)
    end

    it ".recent returns requests within the given minutes" do
      expect(described_class.recent(60).count).to eq(3)
      expect(described_class.recent(60 * 24 * 3).count).to eq(4)
    end

    it ".errors returns requests with error status or error_message" do
      expect(described_class.errors.count).to eq(1)
    end

    it ".successful returns requests without errors" do
      expect(described_class.successful.count).to eq(3)
    end

    it ".for_location filters by location ID in URL" do
      expect(described_class.for_location("LOC1").count).to eq(2)
      expect(described_class.for_location("LOC2").count).to eq(1)
    end

    it ".gets returns GET requests" do
      expect(described_class.gets.count).to eq(2)
    end

    it ".posts returns POST requests" do
      expect(described_class.posts.count).to eq(2)
    end
  end

  describe "#error?" do
    it "returns true when error_message is present" do
      req = build(:api_request, error_message: "Something failed")
      expect(req.error?).to be true
    end

    it "returns true when response_status >= 400" do
      req = build(:api_request, response_status: 500)
      expect(req.error?).to be true
    end

    it "returns false for successful requests" do
      req = build(:api_request, response_status: 200, error_message: nil)
      expect(req.error?).to be false
    end
  end

  describe "factory traits" do
    it ":error sets error fields" do
      req = create(:api_request, :error)
      expect(req.response_status).to eq(500)
      expect(req.error_message).to eq("Internal Server Error")
      expect(req.error?).to be true
    end

    it ":slow sets high duration_ms" do
      req = build(:api_request, :slow)
      expect(req.duration_ms).to eq(2500)
    end

    it ":order_resource sets resource_type and resource_id" do
      req = create(:api_request, :order_resource)
      expect(req.resource_type).to eq("Order")
      expect(req.resource_id).to be_present
    end
  end
end
