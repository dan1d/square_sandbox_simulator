# frozen_string_literal: true

require "spec_helper"

# EntityGenerator does not exist yet in the Square gem. These specs define
# the expected contract, mirroring the Clover gem's EntityGenerator pattern.
# They will drive the implementation.

RSpec.describe "SquareSandboxSimulator::Generators::EntityGenerator" do
  before do
    unless defined?(SquareSandboxSimulator::Generators::EntityGenerator)
      skip "EntityGenerator not yet implemented"
    end
    stub_square_credentials
  end

  let(:base_url) { "https://connect.squareupsandbox.com/v2" }
  let(:generator) { SquareSandboxSimulator::Generators::EntityGenerator.new }

  describe "#initialize" do
    it "creates a generator with default services" do
      expect(generator).to be_a(SquareSandboxSimulator::Generators::EntityGenerator)
      expect(generator.services).to be_a(SquareSandboxSimulator::Services::Square::ServicesManager)
    end

    it "accepts custom services" do
      custom_services = SquareSandboxSimulator::Services::Square::ServicesManager.new
      gen = SquareSandboxSimulator::Generators::EntityGenerator.new(services: custom_services)
      expect(gen.services).to eq(custom_services)
    end

    it "defaults to :restaurant business type" do
      expect(generator.data).to be_a(SquareSandboxSimulator::Generators::DataLoader)
    end
  end

  describe "#setup_categories" do
    it "creates categories via Square Catalog API" do
      # Stub catalog list (check existing)
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub category creation
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "CATEGORY",
              id: "CAT_001",
              category_data: { name: "Appetizers" }
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      result = generator.setup_categories
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_items" do
    it "creates items via Square Catalog API" do
      # Stub catalog list (check existing)
      stub_request(:get, "#{base_url}/catalog/list?types=ITEM")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "CATEGORY", id: "CAT_001", category_data: { name: "Appetizers" } }
            ]
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub item creation
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "ITEM",
              id: "ITEM_001",
              item_data: { name: "Buffalo Wings" }
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      result = generator.setup_items
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_discounts" do
    it "creates discounts via Square Catalog API" do
      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "DISCOUNT",
              id: "DISC_001",
              discount_data: { name: "10% Off" }
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      result = generator.setup_discounts
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_tax_rates" do
    it "creates tax rates via Square Catalog API" do
      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "TAX",
              id: "TAX_001",
              tax_data: { name: "Sales Tax", percentage: "8.25" }
            }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_all" do
    it "returns a hash with all entity types" do
      # Stub all catalog list calls
      stub_request(:get, /#{Regexp.escape(base_url)}\/catalog\/list/)
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub all catalog creation calls
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { type: "ITEM", id: "OBJ_001" }
          }.to_json,
          headers: { "Content-Type" => "application/json" }
        )

      # Stub team/customer endpoints if used
      stub_request(:get, /#{Regexp.escape(base_url)}\/team-members/)
        .to_return(status: 200, body: { team_members: [] }.to_json, headers: { "Content-Type" => "application/json" })
      stub_request(:post, /#{Regexp.escape(base_url)}\/team-members/)
        .to_return(status: 200, body: { team_member: { id: "TM_001" } }.to_json, headers: { "Content-Type" => "application/json" })
      stub_request(:post, /#{Regexp.escape(base_url)}\/customers/)
        .to_return(status: 200, body: { customer: { id: "CUST_001" } }.to_json, headers: { "Content-Type" => "application/json" })
      stub_request(:get, /#{Regexp.escape(base_url)}\/customers/)
        .to_return(status: 200, body: { customers: [] }.to_json, headers: { "Content-Type" => "application/json" })

      result = generator.setup_all
      expect(result).to be_a(Hash)
      expect(result).to have_key(:categories)
      expect(result).to have_key(:items)
    end
  end
end
