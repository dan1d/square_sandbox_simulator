# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Models::SimulatedPayment, :db do
  describe "validations" do
    it "requires tender_name" do
      payment = build(:simulated_payment, tender_name: nil)
      expect(payment).not_to be_valid
      expect(payment.errors[:tender_name]).to include("can't be blank")
    end

    it "requires status" do
      payment = build(:simulated_payment, status: nil)
      expect(payment).not_to be_valid
      expect(payment.errors[:status]).to include("can't be blank")
    end

    it "requires amount to be a non-negative integer" do
      expect(build(:simulated_payment, amount: -1)).not_to be_valid
      expect(build(:simulated_payment, amount: 0)).to be_valid
      expect(build(:simulated_payment, amount: 1500)).to be_valid
    end

    it "rejects non-integer amount" do
      expect(build(:simulated_payment, amount: 9.99)).not_to be_valid
    end
  end

  describe "associations" do
    it "belongs_to simulated_order" do
      payment = create(:simulated_payment, :success)
      expect(payment.simulated_order).to be_a(SquareSandboxSimulator::Models::SimulatedOrder)
    end
  end

  describe "scopes" do
    let!(:order) { create(:simulated_order, :paid) }

    before do
      create(:simulated_payment, :success, :cash_tender, simulated_order: order, amount: 1500)
      create(:simulated_payment, :success, :credit_tender, simulated_order: order, amount: 2000)
      create(:simulated_payment, status: "pending", tender_name: "Cash", simulated_order: order, amount: 500)
      create(:simulated_payment, :refunded, :debit_tender, simulated_order: order, amount: 800)
    end

    it ".successful returns SUCCESS payments" do
      expect(described_class.successful.count).to eq(2)
    end

    it ".pending returns pending payments" do
      expect(described_class.pending.count).to eq(1)
    end

    it ".refunded returns refunded payments" do
      expect(described_class.refunded.count).to eq(1)
    end

    it ".cash returns Cash tender payments" do
      expect(described_class.cash.count).to eq(2)
    end

    it ".by_tender filters by tender name" do
      expect(described_class.by_tender("Credit Card").count).to eq(1)
      expect(described_class.by_tender("Debit Card").count).to eq(1)
    end
  end

  describe "#amount_dollars" do
    it "converts cents to dollars" do
      payment = build(:simulated_payment, amount: 1550)
      expect(payment.amount_dollars).to eq(15.50)
    end

    it "handles nil amount" do
      payment = build(:simulated_payment, amount: nil)
      expect(payment.amount_dollars).to eq(0.0)
    end
  end

  describe "factory traits" do
    it ":success sets status and generates square_payment_id" do
      payment = create(:simulated_payment, :success)
      expect(payment.status).to eq("SUCCESS")
      expect(payment.square_payment_id).to be_present
    end

    it ":cash_tender sets tender_name and payment_type" do
      payment = build(:simulated_payment, :cash_tender)
      expect(payment.tender_name).to eq("Cash")
      expect(payment.payment_type).to eq("cash")
    end

    it ":credit_tender sets tender_name and payment_type" do
      payment = build(:simulated_payment, :credit_tender)
      expect(payment.tender_name).to eq("Credit Card")
      expect(payment.payment_type).to eq("credit")
    end
  end
end
