# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Models::Record do
  describe "abstract class" do
    it "is marked as abstract" do
      expect(described_class.abstract_class).to be true
    end

    it "inherits from ActiveRecord::Base" do
      expect(described_class.superclass).to eq(ActiveRecord::Base)
    end

    it "cannot be instantiated directly" do
      # Abstract classes don't have a table, so creating will raise
      expect do
        described_class.create!
      end.to raise_error(NotImplementedError)
    end

    it "serves as base class for all models" do
      expect(SquareSandboxSimulator::Models::BusinessType.superclass).to eq(described_class)
      expect(SquareSandboxSimulator::Models::Category.superclass).to eq(described_class)
      expect(SquareSandboxSimulator::Models::Item.superclass).to eq(described_class)
      expect(SquareSandboxSimulator::Models::SimulatedOrder.superclass).to eq(described_class)
      expect(SquareSandboxSimulator::Models::SimulatedPayment.superclass).to eq(described_class)
      expect(SquareSandboxSimulator::Models::ApiRequest.superclass).to eq(described_class)
      expect(SquareSandboxSimulator::Models::DailySummary.superclass).to eq(described_class)
    end

    it "is defined inside the Models namespace" do
      expect(described_class.name).to eq("SquareSandboxSimulator::Models::Record")
    end
  end
end
