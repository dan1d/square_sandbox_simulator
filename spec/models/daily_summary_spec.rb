# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Models::DailySummary, :db do
  describe "validations" do
    it "requires merchant_id" do
      summary = build(:daily_summary, merchant_id: nil)
      expect(summary).not_to be_valid
      expect(summary.errors[:merchant_id]).to include("can't be blank")
    end

    it "requires business_date" do
      summary = build(:daily_summary, business_date: nil)
      expect(summary).not_to be_valid
      expect(summary.errors[:business_date]).to include("can't be blank")
    end

    it "enforces uniqueness of business_date scoped to merchant_id" do
      create(:daily_summary, merchant_id: "M1", business_date: Date.today)
      dup = build(:daily_summary, merchant_id: "M1", business_date: Date.today)
      expect(dup).not_to be_valid
    end

    it "allows same date for different merchants" do
      create(:daily_summary, merchant_id: "M1", business_date: Date.today)
      other = build(:daily_summary, merchant_id: "M2", business_date: Date.today)
      expect(other).to be_valid
    end
  end

  describe "scopes" do
    before do
      create(:daily_summary, merchant_id: "M1", business_date: Date.today)
      create(:daily_summary, merchant_id: "M1", business_date: Date.yesterday)
      create(:daily_summary, merchant_id: "M2", business_date: Date.today)
      create(:daily_summary, merchant_id: "M1", business_date: 10.days.ago.to_date)
    end

    it ".for_merchant filters by merchant_id" do
      expect(described_class.for_merchant("M1").count).to eq(3)
      expect(described_class.for_merchant("M2").count).to eq(1)
    end

    it ".on_date filters by business_date" do
      expect(described_class.on_date(Date.today).count).to eq(2)
    end

    it ".today returns today's summaries" do
      expect(described_class.today.count).to eq(2)
    end

    it ".between_dates filters date range" do
      expect(described_class.between_dates(Date.yesterday, Date.today).count).to eq(3)
    end

    it ".recent returns summaries within given days" do
      expect(described_class.recent(7).count).to eq(3)
      expect(described_class.recent(30).count).to eq(4)
    end
  end

  describe ".generate_for!" do
    it "creates a summary from simulated orders" do
      order = create(:simulated_order, :paid, square_location_id: "M1", business_date: Date.today)
      create(:simulated_payment, :success, simulated_order: order, amount: order.total)

      summary = described_class.generate_for!("M1", Date.today)

      expect(summary).to be_persisted
      expect(summary.order_count).to eq(1)
      expect(summary.total_revenue).to eq(order.total)
    end

    it "updates existing summary on re-run" do
      create(:simulated_order, :paid, square_location_id: "M1", business_date: Date.today)
      described_class.generate_for!("M1", Date.today)

      create(:simulated_order, :paid, square_location_id: "M1", business_date: Date.today)
      summary = described_class.generate_for!("M1", Date.today)

      expect(summary.order_count).to eq(2)
      expect(described_class.where(merchant_id: "M1", business_date: Date.today).count).to eq(1)
    end

    it "retries on RecordNotUnique and succeeds on second attempt" do
      create(:simulated_order, :paid, square_location_id: "M1", business_date: Date.today)

      call_count = 0
      original_save = instance_method = nil

      # Simulate a unique constraint violation on the first save! call only
      allow_any_instance_of(described_class).to receive(:save!).and_wrap_original do |method, *args|
        call_count += 1
        if call_count == 1
          raise ActiveRecord::RecordNotUnique, "duplicate key value violates unique constraint"
        end

        method.call(*args)
      end

      summary = described_class.generate_for!("M1", Date.today)

      expect(summary).to be_persisted
      expect(call_count).to eq(2)
    end
  end

  describe "#total_revenue_dollars" do
    it "converts cents to dollars" do
      summary = build(:daily_summary, total_revenue: 425_000)
      expect(summary.total_revenue_dollars).to eq(4250.0)
    end

    it "handles nil" do
      summary = build(:daily_summary, total_revenue: nil)
      expect(summary.total_revenue_dollars).to eq(0.0)
    end
  end

  describe "factory traits" do
    it ":busy_day has realistic high-volume data" do
      summary = create(:daily_summary, :busy_day)
      expect(summary.order_count).to eq(85)
      expect(summary.total_revenue).to eq(425_000)
      expect(summary.breakdown).to be_a(Hash)
      expect(summary.breakdown["by_meal_period"]).to include("lunch" => 40)
    end

    it ":slow_day has realistic low-volume data" do
      summary = create(:daily_summary, :slow_day)
      expect(summary.order_count).to eq(12)
      expect(summary.refund_count).to eq(0)
    end
  end
end
