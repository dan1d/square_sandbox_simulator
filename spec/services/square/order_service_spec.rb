# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Services::Square::OrderService do
  before { stub_square_credentials }

  let(:service) { described_class.new }
  let(:base_url) { "https://connect.squareupsandbox.com/v2" }

  describe "#create_order" do
    let(:line_items) do
      [
        {
          "name" => "Latte",
          "quantity" => "1",
          "base_price_money" => { "amount" => 450, "currency" => "USD" },
        },
      ]
    end

    it "creates an order with line items" do
      stub_request(:post, "#{base_url}/orders")
        .with do |req|
          body = JSON.parse(req.body)
          body["order"]["location_id"] == "TEST_LOCATION_ID" &&
            body["order"]["line_items"].size == 1
        end
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORDER_001",
              location_id: "TEST_LOCATION_ID",
              state: "OPEN",
              line_items: line_items,
              total_money: { amount: 450, currency: "USD" },
              version: 1,
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.create_order(line_items: line_items)

      expect(order["id"]).to eq("ORDER_001")
      expect(order["state"]).to eq("OPEN")
      expect(order["line_items"].size).to eq(1)
    end

    it "includes customer_id when provided" do
      stub_request(:post, "#{base_url}/orders")
        .with do |req|
          body = JSON.parse(req.body)
          body["order"]["customer_id"] == "CUST_001"
        end
        .to_return(
          status: 200,
          body: {
            order: { id: "ORDER_002", customer_id: "CUST_001", state: "OPEN" },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.create_order(line_items: line_items, customer_id: "CUST_001")

      expect(order["customer_id"]).to eq("CUST_001")
    end

    it "includes discounts when provided" do
      discounts = [
        { "name" => "10% Off", "percentage" => "10.0", "scope" => "ORDER" },
      ]

      stub_request(:post, "#{base_url}/orders")
        .with do |req|
          body = JSON.parse(req.body)
          body["order"]["discounts"].size == 1
        end
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORDER_003",
              state: "OPEN",
              discounts: discounts,
              total_discount_money: { amount: 45, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.create_order(line_items: line_items, discounts: discounts)

      expect(order["discounts"].size).to eq(1)
    end

    it "includes taxes when provided" do
      taxes = [
        { "name" => "Sales Tax", "percentage" => "8.25", "scope" => "ORDER" },
      ]

      stub_request(:post, "#{base_url}/orders")
        .with do |req|
          body = JSON.parse(req.body)
          body["order"]["taxes"].size == 1
        end
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORDER_004",
              state: "OPEN",
              taxes: taxes,
              total_tax_money: { amount: 37, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.create_order(line_items: line_items, taxes: taxes)

      expect(order["taxes"].size).to eq(1)
    end

    it "includes idempotency_key in the request" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: { order: { id: "ORDER_005", state: "OPEN" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.create_order(line_items: line_items)

      expect(WebMock).to(have_requested(:post, "#{base_url}/orders")
        .with { |req| JSON.parse(req.body).key?("idempotency_key") })
    end
  end

  describe "#get_order" do
    it "fetches a single order via batch-retrieve" do
      stub_request(:post, "#{base_url}/orders/batch-retrieve")
        .with do |req|
          body = JSON.parse(req.body)
          body["order_ids"] == ["ORDER_001"]
        end
        .to_return(
          status: 200,
          body: {
            orders: [
              {
                id: "ORDER_001",
                location_id: "TEST_LOCATION_ID",
                state: "OPEN",
                total_money: { amount: 450, currency: "USD" },
              },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.get_order("ORDER_001")

      expect(order["id"]).to eq("ORDER_001")
      expect(order["total_money"]["amount"]).to eq(450)
    end

    it "returns nil when order is not found" do
      stub_request(:post, "#{base_url}/orders/batch-retrieve")
        .to_return(
          status: 200,
          body: { orders: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.get_order("NONEXISTENT")

      expect(order).to be_nil
    end
  end

  describe "#search_orders" do
    it "searches orders by location" do
      stub_request(:post, "#{base_url}/orders/search")
        .with do |req|
          body = JSON.parse(req.body)
          body["location_ids"] == ["TEST_LOCATION_ID"]
        end
        .to_return(
          status: 200,
          body: {
            orders: [
              { id: "ORDER_001", state: "COMPLETED" },
              { id: "ORDER_002", state: "OPEN" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      orders = service.search_orders

      expect(orders.size).to eq(2)
    end

    it "includes filters when provided" do
      filters = {
        "state_filter" => { "states" => ["COMPLETED"] },
      }

      stub_request(:post, "#{base_url}/orders/search")
        .with do |req|
          body = JSON.parse(req.body)
          body["query"]["filter"]["state_filter"]["states"] == ["COMPLETED"]
        end
        .to_return(
          status: 200,
          body: {
            orders: [{ id: "ORDER_001", state: "COMPLETED" }],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      orders = service.search_orders(filters: filters)

      expect(orders.size).to eq(1)
      expect(orders.first["state"]).to eq("COMPLETED")
    end

    it "returns empty array when no orders match" do
      stub_request(:post, "#{base_url}/orders/search")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      orders = service.search_orders

      expect(orders).to eq([])
    end
  end

  describe "#update_order" do
    it "updates an order with version for optimistic concurrency" do
      stub_request(:put, "#{base_url}/orders/ORDER_001")
        .with do |req|
          body = JSON.parse(req.body)
          body["order"]["version"] == 1 &&
            body["order"]["location_id"] == "TEST_LOCATION_ID"
        end
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORDER_001",
              state: "COMPLETED",
              version: 2,
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.update_order("ORDER_001",
                                   fields: { "state" => "COMPLETED" },
                                   version: 1)

      expect(order["state"]).to eq("COMPLETED")
      expect(order["version"]).to eq(2)
    end
  end

  describe "#create_order with nil response" do
    let(:line_items) do
      [{ "name" => "Latte", "quantity" => "1", "base_price_money" => { "amount" => 450, "currency" => "USD" } }]
    end

    it "returns nil when response has no order key" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.create_order(line_items: line_items)

      expect(order).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      order = service.create_order(line_items: line_items)

      expect(order).to be_nil
    end
  end

  describe "#get_order with nil response" do
    it "returns nil when response is nil (empty body)" do
      stub_request(:post, "#{base_url}/orders/batch-retrieve")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      order = service.get_order("ORDER_NIL")

      expect(order).to be_nil
    end
  end

  describe "#search_orders with nil response" do
    it "returns empty array when response is nil (empty body)" do
      stub_request(:post, "#{base_url}/orders/search")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      orders = service.search_orders

      expect(orders).to eq([])
    end
  end

  describe "#update_order with nil response" do
    it "returns nil when response has no order key" do
      stub_request(:put, "#{base_url}/orders/ORDER_EMPTY")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.update_order("ORDER_EMPTY", fields: { "state" => "COMPLETED" }, version: 1)

      expect(order).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:put, "#{base_url}/orders/ORDER_NIL")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      order = service.update_order("ORDER_NIL", fields: { "state" => "COMPLETED" }, version: 1)

      expect(order).to be_nil
    end
  end

  describe "#calculate_order" do
    it "calculates order totals without creating" do
      line_items = [
        {
          "name" => "Latte",
          "quantity" => "2",
          "base_price_money" => { "amount" => 450, "currency" => "USD" },
        },
      ]

      stub_request(:post, "#{base_url}/orders/calculate")
        .with do |req|
          body = JSON.parse(req.body)
          body["order"]["line_items"].size == 1
        end
        .to_return(
          status: 200,
          body: {
            order: {
              line_items: line_items,
              total_money: { amount: 900, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.calculate_order(line_items: line_items)

      expect(order["total_money"]["amount"]).to eq(900)
    end

    it "returns nil when response has no order key" do
      line_items = [
        { "name" => "Latte", "quantity" => "1", "base_price_money" => { "amount" => 450, "currency" => "USD" } },
      ]

      stub_request(:post, "#{base_url}/orders/calculate")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = service.calculate_order(line_items: line_items)

      expect(order).to be_nil
    end

    it "returns nil when response body is empty" do
      line_items = [
        { "name" => "Latte", "quantity" => "1", "base_price_money" => { "amount" => 450, "currency" => "USD" } },
      ]

      stub_request(:post, "#{base_url}/orders/calculate")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      order = service.calculate_order(line_items: line_items)

      expect(order).to be_nil
    end
  end
end
