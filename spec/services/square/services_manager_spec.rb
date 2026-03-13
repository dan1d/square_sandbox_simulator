# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Services::Square::ServicesManager do
  before { stub_square_credentials }

  let(:config) { create_test_config }
  let(:manager) { described_class.new(config: config) }

  describe "service accessors" do
    it "provides a catalog service" do
      expect(manager.catalog).to be_a(SquareSandboxSimulator::Services::Square::CatalogService)
    end

    it "provides an order service" do
      expect(manager.order).to be_a(SquareSandboxSimulator::Services::Square::OrderService)
    end

    it "provides a payment service" do
      expect(manager.payment).to be_a(SquareSandboxSimulator::Services::Square::PaymentService)
    end

    it "provides a customer service" do
      expect(manager.customer).to be_a(SquareSandboxSimulator::Services::Square::CustomerService)
    end

    it "provides a team service" do
      expect(manager.team).to be_a(SquareSandboxSimulator::Services::Square::TeamService)
    end
  end

  describe "thread-safe memoization" do
    it "returns the same catalog instance on multiple calls" do
      catalog1 = manager.catalog
      catalog2 = manager.catalog

      expect(catalog1).to be(catalog2)
    end

    it "returns the same order instance on multiple calls" do
      order1 = manager.order
      order2 = manager.order

      expect(order1).to be(order2)
    end

    it "returns the same payment instance on multiple calls" do
      payment1 = manager.payment
      payment2 = manager.payment

      expect(payment1).to be(payment2)
    end
  end

  describe "#clear_services" do
    it "clears all cached service instances" do
      catalog_before = manager.catalog
      manager.clear_services
      catalog_after = manager.catalog

      expect(catalog_before).not_to be(catalog_after)
    end

    it "does not clear config or mutex" do
      manager.catalog
      manager.clear_services

      expect(manager.config).to eq(config)
      expect(manager.catalog).to be_a(SquareSandboxSimulator::Services::Square::CatalogService)
    end
  end

  describe "configuration passthrough" do
    it "passes config to each service" do
      expect(manager.catalog.config).to eq(config)
      expect(manager.order.config).to eq(config)
      expect(manager.payment.config).to eq(config)
      expect(manager.customer.config).to eq(config)
      expect(manager.team.config).to eq(config)
    end
  end
end
