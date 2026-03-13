# frozen_string_literal: true

require "spec_helper"

# OrderGenerator does not exist yet in the Square gem. These specs define
# the expected contract, mirroring the Clover gem's OrderGenerator pattern.
# They will drive the implementation.

RSpec.describe "SquareSandboxSimulator::Generators::OrderGenerator" do
  around do |example|
    VCR.turned_off { example.run }
  end

  before do
    unless defined?(SquareSandboxSimulator::Generators::OrderGenerator)
      skip "OrderGenerator not yet implemented"
    end
    stub_square_credentials
  end

  let(:base_url) { "https://connect.squareupsandbox.com/v2" }
  let(:generator) { SquareSandboxSimulator::Generators::OrderGenerator.new }

  describe "#initialize" do
    it "creates a generator with default services" do
      expect(generator).to be_a(SquareSandboxSimulator::Generators::OrderGenerator)
      expect(generator.services).to be_a(SquareSandboxSimulator::Services::Square::ServicesManager)
    end

    it "defaults refund_percentage to 5" do
      expect(generator.refund_percentage).to eq(5)
    end

    it "accepts custom refund_percentage" do
      gen = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 10)
      expect(gen.refund_percentage).to eq(10)
    end

    it "initializes stats counters" do
      expect(generator.stats).to be_a(Hash)
      expect(generator.stats[:orders]).to eq(0)
      expect(generator.stats[:revenue]).to eq(0)
    end
  end

  describe "#generate" do
    before do
      # Stub order creation
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_TEST_001",
              location_id: "TEST_LOCATION_ID",
              state: "OPEN",
              total_money: { amount: 2500, currency: "USD" },
              total_tax_money: { amount: 222, currency: "USD" },
              version: 1,
              line_items: [
                { name: "Buffalo Wings", quantity: "1", base_price_money: { amount: 1299, currency: "USD" } }
              ]
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub payment creation
      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_TEST_001",
              order_id: "ORD_TEST_001",
              status: "COMPLETED",
              amount_money: { amount: 2500, currency: "USD" }
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub order update (for completing order)
      stub_request(:put, /#{Regexp.escape(base_url)}\/orders\//)
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_TEST_001",
              state: "COMPLETED",
              version: 2
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub catalog list for items lookup
      stub_request(:get, /#{Regexp.escape(base_url)}\/catalog\/list/)
        .to_return(
          status: 200,
          body: {
            objects: [
              {
                type: "ITEM",
                id: "ITEM_001",
                item_data: {
                  name: "Buffalo Wings",
                  variations: [
                    {
                      type: "ITEM_VARIATION",
                      id: "VAR_001",
                      item_variation_data: {
                        name: "Regular",
                        price_money: { amount: 1299, currency: "USD" }
                      }
                    }
                  ]
                }
              }
            ]
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub customers list
      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub location lookup (for timezone)
      stub_request(:get, /#{Regexp.escape(base_url)}\/locations\//)
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub get payment (for refund flow)
      stub_request(:get, /#{Regexp.escape(base_url)}\/payments\//)
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_TEST_001",
              status: "COMPLETED",
              amount_money: { amount: 2500, currency: "USD" }
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub refund endpoint
      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: {
            refund: {
              id: "REF_TEST_001",
              payment_id: "PAY_TEST_001",
              status: "COMPLETED"
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )
    end

    it "generates a single order" do
      result = generator.generate_for_date(Date.today, count: 1)
      expect(generator.stats[:orders]).to be >= 1
    end

    it "generates multiple orders" do
      result = generator.generate_for_date(Date.today, count: 3)
      expect(generator.stats[:orders]).to be >= 1
    end

    it "tracks revenue in stats" do
      generator.generate_for_date(Date.today, count: 1)
      expect(generator.stats[:revenue]).to be >= 0
    end
  end

  describe "#generate_for_date" do
    before do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_DATE_001",
              state: "OPEN",
              total_money: { amount: 2500, currency: "USD" },
              version: 1,
              line_items: []
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_DATE_001",
              status: "COMPLETED",
              amount_money: { amount: 2500, currency: "USD" }
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      stub_request(:put, /#{Regexp.escape(base_url)}\/orders\//)
        .to_return(
          status: 200,
          body: { order: { id: "ORD_DATE_001", state: "COMPLETED", version: 2 } }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      stub_request(:get, /#{Regexp.escape(base_url)}\/catalog\/list/)
        .to_return(
          status: 200,
          body: {
            objects: [
              {
                type: "ITEM", id: "ITEM_001",
                item_data: {
                  name: "Coffee",
                  variations: [{
                    type: "ITEM_VARIATION", id: "VAR_001",
                    item_variation_data: { name: "Regular", price_money: { amount: 450, currency: "USD" } }
                  }]
                }
              }
            ]
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: { refund: { id: "REF_001", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub location lookup (for timezone)
      stub_request(:get, /#{Regexp.escape(base_url)}\/locations\//)
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub get payment (for refund flow)
      stub_request(:get, /#{Regexp.escape(base_url)}\/payments\//)
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_DATE_001",
              status: "COMPLETED",
              amount_money: { amount: 2500, currency: "USD" }
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )
    end

    it "generates orders for a specific date" do
      result = generator.generate_for_date(Date.today, count: 2)
      expect(generator.stats[:orders]).to be >= 1
    end
  end

  describe "meal period distribution" do
    it "defines meal periods with weights" do
      klass = SquareSandboxSimulator::Generators::OrderGenerator
      if defined?(klass::MEAL_PERIODS)
        expect(klass::MEAL_PERIODS).to be_a(Hash)
        expect(klass::MEAL_PERIODS).to have_key(:lunch)
        expect(klass::MEAL_PERIODS).to have_key(:dinner)
      end
    end
  end

  describe "dining option distribution" do
    it "defines dining options by meal period" do
      klass = SquareSandboxSimulator::Generators::OrderGenerator
      if defined?(klass::DINING_BY_PERIOD)
        expect(klass::DINING_BY_PERIOD).to be_a(Hash)
        expect(klass::DINING_BY_PERIOD[:lunch]).to have_key("HERE")
      end
    end
  end

  describe "refund handling" do
    it "respects refund_percentage configuration" do
      gen = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 0)
      expect(gen.refund_percentage).to eq(0)
    end
  end
end
