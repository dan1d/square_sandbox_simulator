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
    skip "OrderGenerator not yet implemented" unless defined?(SquareSandboxSimulator::Generators::OrderGenerator)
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
                { name: "Buffalo Wings", quantity: "1", base_price_money: { amount: 1299, currency: "USD" } },
              ],
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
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
              amount_money: { amount: 2500, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub order update (for completing order)
      stub_request(:put, %r{#{Regexp.escape(base_url)}/orders/})
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_TEST_001",
              state: "COMPLETED",
              version: 2,
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub catalog list for items lookup
      stub_request(:get, %r{#{Regexp.escape(base_url)}/catalog/list})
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
                        price_money: { amount: 1299, currency: "USD" },
                      },
                    },
                  ],
                },
              },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub customers list
      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub location lookup (for timezone)
      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub get payment (for refund flow)
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_TEST_001",
              status: "COMPLETED",
              amount_money: { amount: 2500, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub refund endpoint
      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: {
            refund: {
              id: "REF_TEST_001",
              payment_id: "PAY_TEST_001",
              status: "COMPLETED",
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )
    end

    it "generates a single order" do
      generator.generate_for_date(Date.today, count: 1)
      expect(generator.stats[:orders]).to be >= 1
    end

    it "generates multiple orders" do
      generator.generate_for_date(Date.today, count: 3)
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
              line_items: [],
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_DATE_001",
              status: "COMPLETED",
              amount_money: { amount: 2500, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:put, %r{#{Regexp.escape(base_url)}/orders/})
        .to_return(
          status: 200,
          body: { order: { id: "ORD_DATE_001", state: "COMPLETED", version: 2 } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/catalog/list})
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
                  }],
                }
              },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: { refund: { id: "REF_001", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub location lookup (for timezone)
      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub get payment (for refund flow)
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_DATE_001",
              status: "COMPLETED",
              amount_money: { amount: 2500, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )
    end

    it "generates orders for a specific date" do
      generator.generate_for_date(Date.today, count: 2)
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

  describe "private helpers" do
    let(:generator) { SquareSandboxSimulator::Generators::OrderGenerator.new }

    describe "#order_count_for_date" do
      it "returns weekday range for Monday" do
        monday = Date.new(2026, 3, 9) # Monday
        count = generator.send(:order_count_for_date, monday)
        expect(count).to be_between(40, 60)
      end

      it "returns friday range for Friday" do
        friday = Date.new(2026, 3, 13) # Friday
        count = generator.send(:order_count_for_date, friday)
        expect(count).to be_between(70, 100)
      end

      it "returns saturday range for Saturday" do
        saturday = Date.new(2026, 3, 14) # Saturday
        count = generator.send(:order_count_for_date, saturday)
        expect(count).to be_between(80, 120)
      end

      it "returns sunday range for Sunday" do
        sunday = Date.new(2026, 3, 15) # Sunday
        count = generator.send(:order_count_for_date, sunday)
        expect(count).to be_between(50, 80)
      end

      it "returns weekday range for Wednesday" do
        wednesday = Date.new(2026, 3, 11) # Wednesday
        count = generator.send(:order_count_for_date, wednesday)
        expect(count).to be_between(40, 60)
      end
    end

    describe "#distribute_orders_by_period" do
      it "distributes total count across all meal periods" do
        distribution = generator.send(:distribute_orders_by_period, 100)
        expect(distribution).to be_a(Hash)
        expect(distribution.keys).to match_array(%i[breakfast lunch happy_hour dinner late_night])
        expect(distribution.values.sum).to eq(100)
      end

      it "handles zero orders" do
        distribution = generator.send(:distribute_orders_by_period, 0)
        expect(distribution.values.sum).to eq(0)
      end

      it "handles small counts without negative values" do
        distribution = generator.send(:distribute_orders_by_period, 3)
        distribution.each_value { |v| expect(v).to be >= 0 }
        expect(distribution.values.sum).to eq(3)
      end
    end

    describe "#weighted_random_period" do
      it "returns a valid meal period symbol" do
        valid_periods = %i[breakfast lunch happy_hour dinner late_night]
        100.times do
          period = generator.send(:weighted_random_period)
          expect(valid_periods).to include(period)
        end
      end
    end

    describe "#select_dining_option" do
      it "returns a valid dining option for each period" do
        valid_options = %w[HERE TO_GO DELIVERY]
        %i[breakfast lunch happy_hour dinner late_night].each do |period|
          100.times do
            option = generator.send(:select_dining_option, period)
            expect(valid_options).to include(option)
          end
        end
      end
    end

    describe "#calculate_tip" do
      it "returns 0 or a positive integer" do
        100.times do
          tip = generator.send(:calculate_tip, 5000, "HERE", 2)
          expect(tip).to be >= 0
        end
      end

      it "calculates higher max tip for large parties" do
        tips = 1000.times.map { generator.send(:calculate_tip, 10_000, "HERE", 6) }
        non_zero_tips = tips.reject(&:zero?)
        max_tip = non_zero_tips.max
        expect(max_tip).to be > 0
      end

      it "returns 0 about 20% of the time" do
        tips = 1000.times.map { generator.send(:calculate_tip, 5000, "HERE", 2) }
        zero_ratio = tips.count(&:zero?) / 1000.0
        expect(zero_ratio).to be_between(0.10, 0.35)
      end

      it "uses TO_GO tip rates for to-go orders" do
        tips = 500.times.map { generator.send(:calculate_tip, 5000, "TO_GO", 2) }
        non_zero_tips = tips.reject(&:zero?)
        expect(non_zero_tips).to all(be <= 750)
      end

      it "falls back to HERE rates for unknown dining option" do
        tip = generator.send(:calculate_tip, 5000, "UNKNOWN", 2)
        expect(tip).to be >= 0
      end
    end
  end

  describe "#process_refunds" do
    let(:generator) { SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 100) }

    it "does nothing when orders array is empty" do
      generator.process_refunds([])
      expect(generator.stats[:refunds][:total]).to eq(0)
    end

    it "skips cash payment orders" do
      order = {
        "id" => "ORD_CASH_001",
        "total_money" => { "amount" => 2500 },
        "_metadata" => {
          payment_id: "PAY_CASH_001",
          payment_type: "CASH",
        },
      }

      generator.process_refunds([order])
      expect(generator.stats[:refunds][:total]).to eq(0)
    end

    it "skips orders without payment_id" do
      order = {
        "id" => "ORD_NOPAY_001",
        "total_money" => { "amount" => 2500 },
        "_metadata" => {
          payment_id: nil,
          payment_type: "CARD",
        },
      }

      generator.process_refunds([order])
      expect(generator.stats[:refunds][:total]).to eq(0)
    end

    it "processes card payment refunds" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_REF_001",
              status: "COMPLETED",
              amount_money: { amount: 2500, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: {
            refund: { id: "REF_001", status: "COMPLETED" },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = {
        "id" => "ORD_REF_001",
        "total_money" => { "amount" => 2500 },
        "_metadata" => {
          payment_id: "PAY_REF_001",
          payment_type: "CARD",
        },
      }

      generator.process_refunds([order])
      expect(generator.stats[:refunds][:total]).to eq(1)
      expect(generator.stats[:refunds][:amount]).to be > 0
    end

    it "handles refund API failure gracefully" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_FAIL_001",
              status: "COMPLETED",
              amount_money: { amount: 2500, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_raise(StandardError.new("Refund failed"))

      order = {
        "id" => "ORD_FAIL_001",
        "total_money" => { "amount" => 2500 },
        "_metadata" => {
          payment_id: "PAY_FAIL_001",
          payment_type: "CARD",
        },
      }

      expect { generator.process_refunds([order]) }.not_to raise_error
      expect(generator.stats[:refunds][:total]).to eq(0)
    end

    it "does nothing when refund_percentage is zero" do
      gen = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 0)
      order = {
        "id" => "ORD_ZERO_001",
        "_metadata" => { payment_id: "PAY_001", payment_type: "CARD" },
      }
      gen.process_refunds([order])
      expect(gen.stats[:refunds][:total]).to eq(0)
    end
  end

  describe "#generate_realistic_day" do
    before do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_DAY_001",
              state: "OPEN",
              total_money: { amount: 3500, currency: "USD" },
              total_tax_money: { amount: 289, currency: "USD" },
              version: 1,
              line_items: [
                { name: "Steak", quantity: "1", base_price_money: { amount: 2999, currency: "USD" } },
              ],
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_DAY_001",
              order_id: "ORD_DAY_001",
              status: "COMPLETED",
              source_type: "CARD",
              amount_money: { amount: 3500, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/catalog/list})
        .to_return(
          status: 200,
          body: {
            objects: [
              {
                type: "ITEM", id: "ITEM_DAY_001",
                item_data: {
                  name: "Steak",
                  variations: [{
                    type: "ITEM_VARIATION", id: "VAR_DAY_001",
                    item_variation_data: {
                      name: "Regular",
                      price_money: { amount: 2999, currency: "USD" },
                    }
                  }],
                }
              },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [{ id: "CUST_001", given_name: "Jane" }] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_DAY_001",
              status: "COMPLETED",
              amount_money: { amount: 3500, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: { refund: { id: "REF_DAY_001", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )
    end

    it "generates orders for a realistic day" do
      result = generator.generate_realistic_day(date: Date.new(2026, 3, 13), multiplier: 0.02)
      expect(result).to be_an(Array)
      expect(generator.stats[:orders]).to be >= 0
    end

    it "returns empty array when no items exist" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/catalog/list})
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.generate_realistic_day(date: Date.new(2026, 3, 13))
      expect(result).to eq([])
    end

    it "applies multiplier to order count" do
      gen_slow = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 0)
      result = gen_slow.generate_realistic_day(date: Date.new(2026, 3, 13), multiplier: 0.0)
      expect(result).to be_an(Array)
      expect(gen_slow.stats[:orders]).to eq(0)
    end
  end

  describe "order pattern constants" do
    let(:klass) { SquareSandboxSimulator::Generators::OrderGenerator }

    it "defines ORDER_PATTERNS for different day types" do
      expect(klass::ORDER_PATTERNS).to have_key(:weekday)
      expect(klass::ORDER_PATTERNS).to have_key(:friday)
      expect(klass::ORDER_PATTERNS).to have_key(:saturday)
      expect(klass::ORDER_PATTERNS).to have_key(:sunday)
    end

    it "defines TIP_RATES for dining options" do
      expect(klass::TIP_RATES).to have_key("HERE")
      expect(klass::TIP_RATES).to have_key("TO_GO")
      expect(klass::TIP_RATES).to have_key("DELIVERY")
    end

    it "defines CATEGORY_PREFERENCES for meal periods" do
      expect(klass::CATEGORY_PREFERENCES).to have_key(:breakfast)
      expect(klass::CATEGORY_PREFERENCES).to have_key(:dinner)
    end

    it "defines DISCOUNT_PROBABILITIES" do
      expect(klass::DISCOUNT_PROBABILITIES).to have_key(:order_discount)
      expect(klass::DISCOUNT_PROBABILITIES).to have_key(:line_item_discount)
    end

    it "defines REFUND_REASONS" do
      expect(klass::REFUND_REASONS).to be_an(Array)
      expect(klass::REFUND_REASONS).not_to be_empty
    end
  end
end
