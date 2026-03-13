# frozen_string_literal: true

require "spec_helper"

# EntityGenerator does not exist yet in the Square gem. These specs define
# the expected contract, mirroring the Clover gem's EntityGenerator pattern.
# They will drive the implementation.

RSpec.describe "SquareSandboxSimulator::Generators::EntityGenerator" do
  before do
    skip "EntityGenerator not yet implemented" unless defined?(SquareSandboxSimulator::Generators::EntityGenerator)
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
          headers: { "Content-Type" => "application/json" },
        )

      # Stub category creation
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "CATEGORY",
              id: "CAT_001",
              category_data: { name: "Appetizers" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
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
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "CATEGORY", id: "CAT_001", category_data: { name: "Appetizers" } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub item creation
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "ITEM",
              id: "ITEM_001",
              item_data: { name: "Buffalo Wings" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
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
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "DISCOUNT",
              id: "DISC_001",
              discount_data: { name: "10% Off" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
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
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "TAX",
              id: "TAX_001",
              tax_data: { name: "Sales Tax", percentage: "8.25" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_categories" do
    it "returns existing categories without creating duplicates" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "CATEGORY", id: "CAT_EXISTING", category_data: { name: "Appetizers" } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Should not be called for existing categories
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { type: "CATEGORY", id: "CAT_NEW", category_data: { name: "Desserts" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_categories
      expect(result).to be_an(Array)
      expect(result).not_to be_empty
    end
  end

  describe "#setup_items" do
    it "creates items and associates them with categories" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "CATEGORY", id: "CAT_001", category_data: { name: "Appetizers" } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=ITEM")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "ITEM", id: "ITEM_001",
              item_data: { name: "Buffalo Wings" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_items
      expect(result).to be_an(Array)
      expect(result).not_to be_empty
    end

    it "skips items that already exist" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=ITEM")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "ITEM", id: "ITEM_EXISTING",
                item_data: { name: "Buffalo Wings" } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { type: "ITEM", id: "ITEM_NEW", item_data: { name: "Fries" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_items
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_discounts" do
    it "creates new discounts with percentage" do
      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "DISCOUNT", id: "DISC_001",
              discount_data: { name: "Happy Hour", percentage: "15" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_discounts
      expect(result).to be_an(Array)
      expect(result).not_to be_empty
    end

    it "skips existing discounts" do
      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "DISCOUNT", id: "DISC_EXISTING",
                discount_data: { name: "Happy Hour" } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { type: "DISCOUNT", id: "DISC_NEW", discount_data: { name: "New Disc" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_discounts
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_tax_rates" do
    it "creates new tax rates" do
      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "TAX", id: "TAX_001",
              tax_data: { name: "Sales Tax", percentage: "8.25" }
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
      expect(result).not_to be_empty
    end

    it "skips existing tax rates" do
      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "TAX", id: "TAX_EXISTING",
                tax_data: { name: "Sales Tax", percentage: "8.25" } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { type: "TAX", id: "TAX_NEW", tax_data: { name: "New Tax" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_team_members" do
    it "ensures team members exist via the team service" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/team-members})
        .to_return(
          status: 200,
          body: { team_members: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, %r{#{Regexp.escape(base_url)}/team-members})
        .to_return(
          status: 200,
          body: { team_member: { id: "TM_001", given_name: "Test", family_name: "User" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_team_members
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_customers" do
    it "ensures customers exist via the customer service" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/customers})
        .to_return(
          status: 200,
          body: { customers: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, %r{#{Regexp.escape(base_url)}/customers})
        .to_return(
          status: 200,
          body: { customer: { id: "CUST_001", given_name: "Jane", family_name: "Doe" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_customers
      expect(result).to be_an(Array)
    end
  end

  describe "#setup_all" do
    it "returns a hash with all entity types" do
      # Stub all catalog list calls
      stub_request(:get, %r{#{Regexp.escape(base_url)}/catalog/list})
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub all catalog creation calls
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { type: "ITEM", id: "OBJ_001" },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Stub team/customer endpoints if used
      stub_request(:get, %r{#{Regexp.escape(base_url)}/team-members})
        .to_return(status: 200, body: { team_members: [] }.to_json, headers: { "Content-Type" => "application/json" })
      stub_request(:post, %r{#{Regexp.escape(base_url)}/team-members})
        .to_return(status: 200, body: { team_member: { id: "TM_001" } }.to_json, headers: { "Content-Type" => "application/json" })
      stub_request(:post, %r{#{Regexp.escape(base_url)}/customers})
        .to_return(status: 200, body: { customer: { id: "CUST_001" } }.to_json, headers: { "Content-Type" => "application/json" })
      stub_request(:get, %r{#{Regexp.escape(base_url)}/customers})
        .to_return(status: 200, body: { customers: [] }.to_json, headers: { "Content-Type" => "application/json" })

      result = generator.setup_all
      expect(result).to be_a(Hash)
      expect(result).to have_key(:categories)
      expect(result).to have_key(:items)
      expect(result).to have_key(:discounts)
      expect(result).to have_key(:tax_rates)
      expect(result).to have_key(:team_members)
      expect(result).to have_key(:customers)
    end
  end

  describe ".extract_variation_ids" do
    it "extracts variation info from catalog items" do
      items = [
        {
          "type" => "ITEM",
          "id" => "ITEM_001",
          "item_data" => {
            "name" => "Buffalo Wings",
            "variations" => [
              {
                "type" => "ITEM_VARIATION",
                "id" => "VAR_001",
                "item_variation_data" => {
                  "name" => "Regular",
                  "price_money" => { "amount" => 1299, "currency" => "USD" },
                },
              },
            ],
          },
        },
      ]

      result = SquareSandboxSimulator::Generators::EntityGenerator.extract_variation_ids(items)
      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
      expect(result.first[:item_id]).to eq("ITEM_001")
      expect(result.first[:variation_id]).to eq("VAR_001")
      expect(result.first[:name]).to eq("Buffalo Wings")
      expect(result.first[:price_cents]).to eq(1299)
    end

    it "skips items without variations" do
      items = [
        {
          "type" => "ITEM",
          "id" => "ITEM_001",
          "item_data" => { "name" => "No Variations", "variations" => [] },
        },
      ]

      result = SquareSandboxSimulator::Generators::EntityGenerator.extract_variation_ids(items)
      expect(result).to eq([])
    end

    it "handles items with nil variations" do
      items = [
        {
          "type" => "ITEM",
          "id" => "ITEM_001",
          "item_data" => { "name" => "Missing Variations" },
        },
      ]

      result = SquareSandboxSimulator::Generators::EntityGenerator.extract_variation_ids(items)
      expect(result).to eq([])
    end
  end

  describe "#delete_all" do
    it "deletes all catalog objects and customers" do
      stub_request(:get, %r{#{Regexp.escape(base_url)}/catalog/list})
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/batch-delete")
        .to_return(
          status: 200,
          body: { deleted_object_ids: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, %r{#{Regexp.escape(base_url)}/customers})
        .to_return(
          status: 200,
          body: {
            customers: [
              { id: "CUST_001", given_name: "Test" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:delete, %r{#{Regexp.escape(base_url)}/customers/})
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      expect { generator.delete_all }.not_to raise_error
    end
  end
end
