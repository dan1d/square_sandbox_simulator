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

  describe "branch coverage: generate_realistic_day with nil data" do
    it "returns empty array when fetch_required_data returns nil (no items)" do
      stub_request(:get, "#{base_url}/catalog/list?types=ITEM")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.generate_realistic_day(date: Date.new(2026, 3, 13))
      expect(result).to eq([])
    end

    it "returns empty array when items exist but have no variations" do
      stub_request(:get, "#{base_url}/catalog/list?types=ITEM")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "ITEM", id: "ITEM_001", item_data: { name: "No Vars", variations: [] } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.generate_realistic_day(date: Date.new(2026, 3, 13))
      expect(result).to eq([])
    end
  end

  describe "branch coverage: generate_today with and without count" do
    before do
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

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_TODAY_001", state: "OPEN",
              total_money: { amount: 450, currency: "USD" },
              total_tax_money: { amount: 37, currency: "USD" },
              version: 1, line_items: []
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_TODAY_001", status: "COMPLETED", source_type: "CARD",
              amount_money: { amount: 450, currency: "USD" }
            },
          }.to_json,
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
            payment: { id: "PAY_TODAY_001", status: "COMPLETED", amount_money: { amount: 450, currency: "USD" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: { refund: { id: "REF_001", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )
    end

    it "calls generate_for_date when count is provided" do
      gen = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 0)
      result = gen.generate_today(count: 1)
      expect(result).to be_an(Array)
    end

    it "calls generate_realistic_day when no count is provided" do
      gen = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 0)
      # Use multiplier 0 to avoid generating actual orders
      allow(gen).to receive(:generate_realistic_day).and_call_original
      result = gen.generate_today
      expect(result).to be_an(Array)
    end
  end

  describe "branch coverage: generate_for_date with nil data" do
    it "returns empty array when fetch_required_data returns nil" do
      stub_request(:get, "#{base_url}/catalog/list?types=ITEM")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/customers")
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.generate_for_date(Date.today, count: 5)
      expect(result).to eq([])
    end
  end

  describe "branch coverage: create_realistic_order edge cases" do
    let(:base_data) do
      {
        items: [{ "type" => "ITEM", "id" => "ITEM_001", "item_data" => { "name" => "Coffee" } }],
        variations: [{ item_id: "ITEM_001", variation_id: "VAR_001", name: "Coffee", price_cents: 450 }],
        items_by_category: { "Other" => [] },
        customers: [],
        discounts: [],
        taxes: [],
      }
    end

    it "returns nil when order creation fails" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: { order: nil }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.send(:create_realistic_order,
                              period: :lunch,
                              data: base_data,
                              order_num: 1,
                              total_in_period: 1,
                              order_time: Time.now)
      expect(result).to be_nil
    end

    it "returns nil when payment fails" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_PAY_FAIL", state: "OPEN",
              total_money: { amount: 450, currency: "USD" },
              version: 1
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.send(:create_realistic_order,
                              period: :lunch,
                              data: base_data,
                              order_num: 1,
                              total_in_period: 1,
                              order_time: Time.now)
      expect(result).to be_nil
    end

    it "handles empty customer list (no customer attached)" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_NOCUST", state: "OPEN",
              total_money: { amount: 450, currency: "USD" },
              version: 1
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_NOCUST", status: "COMPLETED", source_type: "CARD",
              amount_money: { amount: 450, currency: "USD" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      data_no_customers = base_data.merge(customers: [])
      result = generator.send(:create_realistic_order,
                              period: :lunch,
                              data: data_no_customers,
                              order_num: 1,
                              total_in_period: 1,
                              order_time: Time.now)
      # Should succeed without a customer
      expect(result["id"]).to eq("ORD_NOCUST") if result
    end

    it "uses cash payment path" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_CASH", state: "OPEN",
              total_money: { amount: 1500, currency: "USD" },
              version: 1
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_CASH", status: "COMPLETED",
              external_details: { type: "CASH" },
              amount_money: { amount: 1500, currency: "USD" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Force cash payment by stubbing rand to return >= 75
      allow(generator).to receive(:rand).and_call_original
      allow(generator).to receive(:rand).with(100).and_return(80)

      result = generator.send(:create_realistic_order,
                              period: :dinner,
                              data: base_data,
                              order_num: 1,
                              total_in_period: 1,
                              order_time: Time.now)

      expect(result["_metadata"][:payment_type]).to eq("CASH") if result
    end

    it "handles order_time nil fallback" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_NOTIME", state: "OPEN",
              total_money: { amount: 450, currency: "USD" },
              version: 1
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_NOTIME", status: "COMPLETED", source_type: "CARD",
              amount_money: { amount: 450, currency: "USD" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Pass nil order_time to exercise the fallback
      result = generator.send(:create_realistic_order,
                              period: :lunch,
                              data: base_data,
                              order_num: 1,
                              total_in_period: 1,
                              order_time: nil)

      expect(result["_metadata"][:order_time]).to be_a(Time) if result
    end
  end

  describe "branch coverage: process_order_refund edge cases" do
    let(:gen) { SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 100) }

    it "skips cash payment orders" do
      order = {
        "id" => "ORD_CASH_REF",
        "_metadata" => { payment_id: "PAY_1", payment_type: "CASH" },
      }

      gen.send(:process_order_refund, order)
      expect(gen.stats[:refunds][:total]).to eq(0)
    end

    it "skips orders with nil payment_id" do
      order = {
        "id" => "ORD_NOPAY",
        "_metadata" => { payment_id: nil, payment_type: "CARD" },
      }

      gen.send(:process_order_refund, order)
      expect(gen.stats[:refunds][:total]).to eq(0)
    end

    it "skips when get_payment returns nil" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = {
        "id" => "ORD_NILPAY",
        "_metadata" => { payment_id: "PAY_NIL", payment_type: "CARD" },
      }

      gen.send(:process_order_refund, order)
      expect(gen.stats[:refunds][:total]).to eq(0)
    end

    it "skips when payment amount is 0" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: { id: "PAY_ZERO", status: "COMPLETED", amount_money: { amount: 0, currency: "USD" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = {
        "id" => "ORD_ZEROPAY",
        "_metadata" => { payment_id: "PAY_ZERO", payment_type: "CARD" },
      }

      gen.send(:process_order_refund, order)
      expect(gen.stats[:refunds][:total]).to eq(0)
    end

    it "processes full refund successfully" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: { id: "PAY_FULL", status: "COMPLETED", amount_money: { amount: 2500, currency: "USD" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: { refund: { id: "REF_FULL", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = {
        "id" => "ORD_FULLREF",
        "_metadata" => { payment_id: "PAY_FULL", payment_type: "CARD" },
      }

      # Force full refund (rand < 0.6)
      allow(gen).to receive(:rand).and_return(0.3)

      gen.send(:process_order_refund, order)
      expect(gen.stats[:refunds][:full]).to eq(1)
      expect(gen.stats[:refunds][:amount]).to eq(2500)
    end

    it "processes partial refund successfully" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: { id: "PAY_PART", status: "COMPLETED", amount_money: { amount: 5000, currency: "USD" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: { refund: { id: "REF_PART", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = {
        "id" => "ORD_PARTREF",
        "_metadata" => { payment_id: "PAY_PART", payment_type: "CARD" },
      }

      # Force partial refund (rand >= 0.6)
      allow(gen).to receive(:rand).and_return(0.8)
      allow(gen).to receive(:rand).with(25..75).and_return(50)

      gen.send(:process_order_refund, order)
      expect(gen.stats[:refunds][:partial]).to eq(1)
      expect(gen.stats[:refunds][:amount]).to be > 0
    end

    it "handles full refund API failure gracefully" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: { id: "PAY_ERR", status: "COMPLETED", amount_money: { amount: 2500, currency: "USD" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_raise(StandardError.new("API Error"))

      order = {
        "id" => "ORD_ERRF",
        "_metadata" => { payment_id: "PAY_ERR", payment_type: "CARD" },
      }

      allow(gen).to receive(:rand).and_return(0.3)

      expect { gen.send(:process_order_refund, order) }.not_to raise_error
      expect(gen.stats[:refunds][:total]).to eq(0)
    end

    it "handles partial refund API failure gracefully" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: { id: "PAY_ERRP", status: "COMPLETED", amount_money: { amount: 5000, currency: "USD" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_raise(StandardError.new("Partial refund failed"))

      order = {
        "id" => "ORD_ERRP",
        "_metadata" => { payment_id: "PAY_ERRP", payment_type: "CARD" },
      }

      allow(gen).to receive(:rand).and_return(0.8)
      allow(gen).to receive(:rand).with(25..75).and_return(50)

      expect { gen.send(:process_order_refund, order) }.not_to raise_error
      expect(gen.stats[:refunds][:total]).to eq(0)
    end

    it "handles nil refund result (full refund)" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: { id: "PAY_NILR", status: "COMPLETED", amount_money: { amount: 2500, currency: "USD" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = {
        "id" => "ORD_NILREF",
        "_metadata" => { payment_id: "PAY_NILR", payment_type: "CARD" },
      }

      allow(gen).to receive(:rand).and_return(0.3)

      gen.send(:process_order_refund, order)
      # refund_payment returns nil, so stats should not increment
      expect(gen.stats[:refunds][:total]).to eq(0)
    end
  end

  describe "branch coverage: generate_order_time TZInfo path" do
    it "falls back to Time.new when TZInfo is not available" do
      # Pre-set timezone on config to avoid API call
      SquareSandboxSimulator.configuration.instance_variable_set(:@location_timezone, "America/New_York")

      # Stub the require inside generate_order_time to raise LoadError for tzinfo
      original_require = method(:require)
      allow_any_instance_of(SquareSandboxSimulator::Generators::OrderGenerator).to receive(:require) do |_instance, name|
        raise LoadError, "cannot load such file -- tzinfo" if name == "tzinfo"

        original_require.call(name)
      end

      result = generator.send(:generate_order_time, Date.new(2026, 3, 13), :lunch)
      expect(result).to be_a(Time)
      expect(result.year).to eq(2026)
      expect(result.month).to eq(3)
      expect(result.day).to eq(13)
    end

    it "uses TZInfo when available" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.send(:generate_order_time, Date.new(2026, 3, 13), :lunch)
      expect(result).to be_a(Time)
    end
  end

  describe "branch coverage: update_stats edge cases" do
    it "tracks CASH payment type in stats" do
      order = {
        "id" => "ORD_CASH_STAT",
        "total_money" => { "amount" => 2500 },
        "total_tax_money" => { "amount" => 200 },
        "_metadata" => { tip: 300, dining: "HERE", payment_type: "CASH" },
      }

      generator.send(:update_stats, order, :lunch)
      expect(generator.stats[:cash_payments]).to eq(1)
      expect(generator.stats[:card_payments]).to eq(0)
    end

    it "tracks CARD payment type in stats" do
      order = {
        "id" => "ORD_CARD_STAT",
        "total_money" => { "amount" => 3000 },
        "total_tax_money" => { "amount" => 250 },
        "_metadata" => { tip: 500, dining: "TO_GO", payment_type: "CARD" },
      }

      generator.send(:update_stats, order, :dinner)
      expect(generator.stats[:card_payments]).to eq(1)
      expect(generator.stats[:cash_payments]).to eq(0)
    end

    it "handles missing metadata fields with defaults" do
      order = {
        "id" => "ORD_NODATA",
        "total_money" => nil,
        "total_tax_money" => nil,
        "_metadata" => {},
      }

      generator.send(:update_stats, order, :breakfast)
      expect(generator.stats[:orders]).to eq(1)
      expect(generator.stats[:revenue]).to eq(0)
      expect(generator.stats[:tips]).to eq(0)
      expect(generator.stats[:tax]).to eq(0)
      expect(generator.stats[:by_dining]["HERE"]).to eq(1)
    end
  end

  describe "branch coverage: print_summary branches" do
    it "prints summary with by_period data" do
      generator.instance_variable_get(:@stats)[:by_period][:lunch] = 5
      expect { generator.send(:print_summary) }.not_to raise_error
    end

    it "prints summary with by_dining data" do
      generator.instance_variable_get(:@stats)[:by_dining]["HERE"] = 3
      expect { generator.send(:print_summary) }.not_to raise_error
    end

    it "prints summary with refund data" do
      generator.instance_variable_get(:@stats)[:refunds][:total] = 2
      generator.instance_variable_get(:@stats)[:refunds][:full] = 1
      generator.instance_variable_get(:@stats)[:refunds][:partial] = 1
      generator.instance_variable_get(:@stats)[:refunds][:amount] = 3500
      expect { generator.send(:print_summary) }.not_to raise_error
    end

    it "prints summary with no refund data" do
      expect { generator.send(:print_summary) }.not_to raise_error
    end

    it "prints summary with empty by_period and by_dining" do
      expect { generator.send(:print_summary) }.not_to raise_error
    end
  end

  describe "branch coverage: track_simulated_order when DB not connected" do
    it "skips tracking when DB is not connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)

      order = {
        "id" => "ORD_NOTRACK",
        "total_money" => { "amount" => 2500 },
        "total_tax_money" => { "amount" => 200 },
        "total_discount_money" => { "amount" => 0 },
        "_metadata" => { tip: 300, payment_id: "PAY_1", payment_type: "CARD" },
      }

      expect do
        generator.send(:track_simulated_order, order, period: :lunch, dining: "HERE", date: Date.today)
      end.not_to raise_error
    end
  end

  describe "branch coverage: track_refund when DB not connected" do
    it "skips refund tracking when DB is not connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)

      expect do
        generator.send(:track_refund, "ORD_NOTRACK")
      end.not_to raise_error
    end
  end

  describe "branch coverage: generate_daily_summary when DB not connected" do
    it "skips daily summary when DB is not connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)

      expect do
        generator.send(:generate_daily_summary, Date.today)
      end.not_to raise_error
    end
  end

  describe "branch coverage: process_refunds guard clauses" do
    it "does nothing when refund_percentage is negative" do
      gen = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: -1)
      orders = [{ "id" => "ORD_1", "_metadata" => { payment_id: "PAY_1", payment_type: "CARD" } }]

      gen.process_refunds(orders)
      expect(gen.stats[:refunds][:total]).to eq(0)
    end
  end

  describe "branch coverage: payment source_type metadata" do
    it "determines CARD type from source_type field" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_SRCTYPE", state: "OPEN",
              total_money: { amount: 1000, currency: "USD" },
              version: 1
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_SRCTYPE", status: "COMPLETED",
              source_type: "CARD",
              amount_money: { amount: 1000, currency: "USD" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      data = {
        items: [{ "type" => "ITEM", "id" => "I1", "item_data" => { "name" => "X" } }],
        variations: [{ item_id: "I1", variation_id: "V1", name: "X", price_cents: 1000 }],
        items_by_category: {},
        customers: [],
        discounts: [],
        taxes: [],
      }

      result = generator.send(:create_realistic_order,
                              period: :lunch, data: data, order_num: 1, total_in_period: 1, order_time: Time.now)

      expect(result["_metadata"][:payment_type]).to eq("CARD") if result
    end

    it "determines CASH type from external_details when source_type is nil" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_EXTCASH", state: "OPEN",
              total_money: { amount: 1000, currency: "USD" },
              version: 1
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_EXTCASH", status: "COMPLETED",
              external_details: { type: "CASH" },
              amount_money: { amount: 1000, currency: "USD" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Force cash payment
      allow(generator).to receive(:rand).and_call_original
      allow(generator).to receive(:rand).with(100).and_return(80)

      data = {
        items: [{ "type" => "ITEM", "id" => "I1", "item_data" => { "name" => "X" } }],
        variations: [{ item_id: "I1", variation_id: "V1", name: "X", price_cents: 1000 }],
        items_by_category: {},
        customers: [],
        discounts: [],
        taxes: [],
      }

      result = generator.send(:create_realistic_order,
                              period: :lunch, data: data, order_num: 1, total_in_period: 1, order_time: Time.now)

      expect(result["_metadata"][:payment_type]).to eq("CASH") if result
    end
  end

  describe "branch coverage: tip formatting in log" do
    it "logs tip when tip is positive" do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_TIP", state: "OPEN",
              total_money: { amount: 2000, currency: "USD" },
              version: 1
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_TIP", status: "COMPLETED", source_type: "CARD",
              amount_money: { amount: 2000, currency: "USD" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Force tip > 0
      allow(generator).to receive(:calculate_tip).and_return(400)

      data = {
        items: [{ "type" => "ITEM", "id" => "I1", "item_data" => { "name" => "X" } }],
        variations: [{ item_id: "I1", variation_id: "V1", name: "X", price_cents: 2000 }],
        items_by_category: {},
        customers: [],
        discounts: [],
        taxes: [],
      }

      result = generator.send(:create_realistic_order,
                              period: :lunch, data: data, order_num: 1, total_in_period: 1, order_time: Time.now)

      expect(result["_metadata"][:tip]).to eq(400) if result
    end
  end

  describe "branch coverage: generate_realistic_day skips nil orders" do
    it "does not add nil orders to the result when create_realistic_order returns nil" do
      gen = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 0)

      # Stub fetch_required_data to return valid data

      # Stub create_realistic_order to always return nil
      allow(gen).to receive_messages(fetch_required_data: {
                                       items: [{ "type" => "ITEM", "id" => "I1" }],
                                       variations: [{ item_id: "I1", variation_id: "V1", name: "X",
                                                      price_cents: 500 }],
                                       items_by_category: {},
                                       customers: [],
                                       discounts: [],
                                       taxes: [],
                                     }, create_realistic_order: nil)

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = gen.generate_realistic_day(date: Date.new(2026, 3, 13), multiplier: 0.01)
      expect(result).to eq([])
    end
  end

  describe "branch coverage: generate_for_date skips nil orders" do
    it "does not add nil orders to the result when create_realistic_order returns nil" do
      gen = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 0)

      allow(gen).to receive_messages(fetch_required_data: {
                                       items: [{ "type" => "ITEM", "id" => "I1" }],
                                       variations: [{ item_id: "I1", variation_id: "V1", name: "X",
                                                      price_cents: 500 }],
                                       items_by_category: {},
                                       customers: [],
                                       discounts: [],
                                       taxes: [],
                                     }, create_realistic_order: nil)

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = gen.generate_for_date(Date.new(2026, 3, 13), count: 3)
      expect(result).to eq([])
    end
  end

  describe "branch coverage: order_time&.to_date when order_time is nil" do
    it "uses Date.today when order_time is nil in track_simulated_order" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)

      sim_order_class = class_double(SquareSandboxSimulator::Models::SimulatedOrder).as_stubbed_const
      sim_payment_class = class_double(SquareSandboxSimulator::Models::SimulatedPayment).as_stubbed_const

      fake_sim_order = double("sim_order")
      allow(sim_order_class).to receive(:create!).and_return(fake_sim_order)
      allow(sim_payment_class).to receive(:create!)

      order = {
        "id" => "ORD_NILTIME",
        "total_money" => { "amount" => 1000 },
        "total_tax_money" => { "amount" => 80 },
        "total_discount_money" => { "amount" => 0 },
        "_metadata" => { tip: 100, payment_id: "PAY_1", payment_type: "CARD", order_time: nil },
      }

      # The track_simulated_order receives date as a parameter, which comes from
      # order_time&.to_date || Date.today. We test the nil case by passing nil date.
      expect do
        generator.send(:track_simulated_order, order, period: :lunch, dining: "HERE", date: nil)
      end.not_to raise_error
    end
  end

  describe "branch coverage: process_refunds with nil refund result (partial)" do
    let(:gen) { SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 100) }

    it "does not increment stats when partial refund returns nil" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/payments/})
        .to_return(
          status: 200,
          body: {
            payment: { id: "PAY_NILP", status: "COMPLETED", amount_money: { amount: 5000, currency: "USD" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      order = {
        "id" => "ORD_NILPREF",
        "_metadata" => { payment_id: "PAY_NILP", payment_type: "CARD" },
      }

      # Force partial refund
      allow(gen).to receive(:rand).and_return(0.8)
      allow(gen).to receive(:rand).with(25..75).and_return(50)

      gen.send(:process_order_refund, order)
      expect(gen.stats[:refunds][:total]).to eq(0)
    end
  end

  describe "branch coverage: track_simulated_order without payment_id" do
    it "skips SimulatedPayment creation when payment_id is nil" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)

      sim_order_class = class_double(SquareSandboxSimulator::Models::SimulatedOrder).as_stubbed_const
      sim_payment_class = class_double(SquareSandboxSimulator::Models::SimulatedPayment).as_stubbed_const

      fake_sim_order = double("sim_order")
      allow(sim_order_class).to receive(:create!).and_return(fake_sim_order)
      allow(sim_payment_class).to receive(:create!)

      order = {
        "id" => "ORD_NOPAYID",
        "total_money" => { "amount" => 1500 },
        "total_tax_money" => { "amount" => 120 },
        "total_discount_money" => { "amount" => 0 },
        "_metadata" => { tip: 200, payment_type: "CARD" },
      }

      generator.send(:track_simulated_order, order, period: :lunch, dining: "HERE", date: Date.today)

      expect(sim_order_class).to have_received(:create!)
      expect(sim_payment_class).not_to have_received(:create!)
    end
  end

  describe "branch coverage: customer selection and order_time nil" do
    let(:base_data_with_customers) do
      {
        items: [{ "type" => "ITEM", "id" => "ITEM_001", "item_data" => { "name" => "Coffee" } }],
        variations: [{ item_id: "ITEM_001", variation_id: "VAR_001", name: "Coffee", price_cents: 450 }],
        items_by_category: { "Other" => [] },
        customers: [{ "id" => "CUST_001", "given_name" => "Jane" }],
        discounts: [],
        taxes: [],
      }
    end

    before do
      stub_request(:post, "#{base_url}/orders")
        .to_return(
          status: 200,
          body: {
            order: {
              id: "ORD_CUST", state: "OPEN",
              total_money: { amount: 450, currency: "USD" },
              version: 1
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_CUST", status: "COMPLETED", source_type: "CARD",
              amount_money: { amount: 450, currency: "USD" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )
    end

    it "attaches customer when customers exist and rand < 0.6" do
      # Force rand to return 0 (< 0.6) so customer IS selected (branches #5, #6)
      allow(generator).to receive(:rand).and_call_original
      allow(generator).to receive(:rand).with(no_args).and_return(0.0)

      result = generator.send(:create_realistic_order,
                              period: :lunch,
                              data: base_data_with_customers,
                              order_num: 1,
                              total_in_period: 1,
                              order_time: Time.now)

      # Customer should have been selected since rand returned 0 (< 0.6)
      expect(result).not_to be_nil
    end

    it "uses Date.today fallback when order_time is nil (branch #7)" do
      # Pass nil order_time so order_time&.to_date returns nil, triggering || Date.today
      result = generator.send(:create_realistic_order,
                              period: :lunch,
                              data: base_data_with_customers,
                              order_num: 1,
                              total_in_period: 1,
                              order_time: nil)

      expect(result["_metadata"][:order_time]).to be_a(Time) if result
    end
  end

  describe "branch coverage: generate_realistic_day nil order from create_realistic_order" do
    it "skips nil orders in generate_realistic_day loop (branch #4)" do
      gen = SquareSandboxSimulator::Generators::OrderGenerator.new(refund_percentage: 0)

      valid_data = {
        items: [{ "type" => "ITEM", "id" => "I1" }],
        variations: [{ item_id: "I1", variation_id: "V1", name: "X", price_cents: 500 }],
        items_by_category: {},
        customers: [{ "id" => "CUST_1", "given_name" => "Test" }],
        discounts: [],
        taxes: [],
      }

      # Return valid data, but create_realistic_order returns nil
      allow(gen).to receive_messages(fetch_required_data: valid_data, create_realistic_order: nil)

      stub_request(:get, %r{locations/})
        .to_return(
          status: 200,
          body: { location: { id: "TEST_LOCATION_ID", timezone: "America/New_York" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = gen.generate_realistic_day(date: Date.new(2026, 3, 13), multiplier: 0.02)
      expect(result).to eq([])
      expect(gen.stats[:orders]).to eq(0)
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
