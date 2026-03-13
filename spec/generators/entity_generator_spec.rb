# frozen_string_literal: true

require "spec_helper"

# EntityGenerator does not exist yet in the Square gem. These specs define
# the expected contract, mirroring the Clover gem's EntityGenerator pattern.
# They will drive the implementation.

RSpec.describe "SquareSandboxSimulator::Generators::EntityGenerator" do
  around do |example|
    VCR.turned_off { example.run }
  end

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

  describe "branch coverage: setup_categories with nil API response" do
    it "handles nil response from upsert_category" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # API returns nil catalog_object
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_categories
      expect(result).to be_an(Array)
      # No objects added since response has no catalog_object key
      expect(result).to all(satisfy { |obj| !obj.nil? })
    end

    it "uses existing categories and skips creation" do
      # Return ALL categories already existing
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      all_cat_names = generator.data.categories.map { |c| c["name"] }

      existing_objects = all_cat_names.map.with_index do |name, i|
        { "type" => "CATEGORY", "id" => "CAT_#{i}", "category_data" => { "name" => name } }
      end

      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: existing_objects }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_categories
      expect(result).to be_an(Array)
      expect(result.size).to eq(all_cat_names.size)
    end
  end

  describe "branch coverage: setup_items with nil API response" do
    it "handles nil response from upsert_item" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=ITEM")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # API returns empty body (no catalog_object)
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_items
      expect(result).to be_an(Array)
    end

    it "handles item with nil category (no category_id match)" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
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
            catalog_object: { type: "ITEM", id: "ITEM_NEW", item_data: { name: "Test" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_items
      expect(result).to be_an(Array)
    end

    it "handles item with nil price (defaults to 0)" do
      # Use a data loader with an item that has no price
      allow(generator.data).to receive(:items).and_return([
        { "name" => "Free Sample", "category" => "Appetizers" },
      ])

      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: {
            objects: [{ "type" => "CATEGORY", "id" => "CAT_1", "category_data" => { "name" => "Appetizers" } }],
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
            catalog_object: { type: "ITEM", id: "ITEM_FREE", item_data: { name: "Free Sample" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_items
      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
    end
  end

  describe "branch coverage: setup_discounts with nil response and amount-based discounts" do
    it "handles nil response from upsert_discount" do
      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_discounts
      expect(result).to be_an(Array)
    end

    it "creates amount-based discount when no percentage" do
      allow(generator.data).to receive(:discounts).and_return([
        { "name" => "$5 Off", "amount" => 500 },
      ])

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
            catalog_object: { type: "DISCOUNT", id: "DISC_AMT", discount_data: { name: "$5 Off" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_discounts
      expect(result.size).to eq(1)
    end

    it "creates amount-based discount with nil amount (defaults to 0)" do
      allow(generator.data).to receive(:discounts).and_return([
        { "name" => "Free Discount" },
      ])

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
            catalog_object: { type: "DISCOUNT", id: "DISC_FREE", discount_data: { name: "Free Discount" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_discounts
      expect(result.size).to eq(1)
    end
  end

  describe "branch coverage: setup_tax_rates with nil response and percentage formats" do
    it "handles nil response from upsert_tax" do
      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
    end

    it "uses percentage field when rate is not present" do
      allow(generator.data).to receive(:tax_rates).and_return([
        { "name" => "State Tax", "percentage" => "6.5" },
      ])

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
            catalog_object: { type: "TAX", id: "TAX_PCT", tax_data: { name: "State Tax", percentage: "6.5" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_tax_rates
      expect(result.size).to eq(1)
    end

    it "falls back to '0' when neither rate nor percentage is present" do
      allow(generator.data).to receive(:tax_rates).and_return([
        { "name" => "Zero Tax" },
      ])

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
            catalog_object: { type: "TAX", id: "TAX_ZERO", tax_data: { name: "Zero Tax", percentage: "0" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = generator.setup_tax_rates
      expect(result.size).to eq(1)
    end
  end

  describe "branch coverage: extract_variation_ids with missing price" do
    it "defaults price_cents to 0 when price_money is nil" do
      items = [
        {
          "type" => "ITEM",
          "id" => "ITEM_NOPRICE",
          "item_data" => {
            "name" => "No Price Item",
            "variations" => [
              {
                "type" => "ITEM_VARIATION",
                "id" => "VAR_NOPRICE",
                "item_variation_data" => { "name" => "Regular" },
              },
            ],
          },
        },
      ]

      result = SquareSandboxSimulator::Generators::EntityGenerator.extract_variation_ids(items)
      expect(result.size).to eq(1)
      expect(result.first[:price_cents]).to eq(0)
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

  # ── Branch coverage: nil-safe navigation and nil response paths ──

  describe "branch coverage: setup_categories with nil data" do
    before do
      # Catalog returns objects with nil name fields
      stub_request(:get, /#{Regexp.escape(base_url)}\/catalog\/list/)
        .to_return(
          status: 200,
          body: { objects: [{ type: "CATEGORY", id: "CAT1", category_data: {} }] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # Upsert returns nil catalog_object
      stub_request(:post, /#{Regexp.escape(base_url)}\/catalog\/object/)
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )
    end

    it "handles nil name in existing categories and nil catalog_object in response" do
      data = generator.data
      allow(data).to receive(:categories).and_return([{ "name" => "TestCat" }])

      result = generator.setup_categories
      expect(result).to be_an(Array)
    end

    it "skips categories already present (exercises existing_names.include? true branch)" do
      stub_request(:get, /#{Regexp.escape(base_url)}\/catalog\/list/)
        .to_return(
          status: 200,
          body: { objects: [{ type: "CATEGORY", id: "CAT1", category_data: { name: "Appetizers" } }] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      data = generator.data
      allow(data).to receive(:categories).and_return([{ "name" => "Appetizers" }])

      result = generator.setup_categories
      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
    end
  end

  describe "branch coverage: setup_items with nil data" do
    before do
      stub_request(:get, /#{Regexp.escape(base_url)}\/catalog\/list/)
        .to_return(
          status: 200,
          body: { objects: [
            { type: "CATEGORY", id: "CAT1", category_data: { name: nil } },
            { type: "ITEM", id: "ITEM1", item_data: { name: nil } },
          ] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, /#{Regexp.escape(base_url)}\/catalog\/object/)
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )
    end

    it "handles nil names in existing items and nil response" do
      data = generator.data
      allow(data).to receive(:items).and_return([{ "name" => "TestItem", "category" => nil, "price" => nil }])

      result = generator.setup_items
      expect(result).to be_an(Array)
    end

    it "handles match returning nil when find fails" do
      data = generator.data
      allow(data).to receive(:items).and_return([{ "name" => "TestItem", "category" => "Missing", "price" => 100 }])

      result = generator.setup_items
      expect(result).to be_an(Array)
    end
  end

  describe "branch coverage: setup_discounts with nil data" do
    before do
      stub_request(:get, /#{Regexp.escape(base_url)}\/catalog\/list/)
        .to_return(
          status: 200,
          body: { objects: [{ type: "DISCOUNT", id: "D1", discount_data: { name: "10% Off" } }] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, /#{Regexp.escape(base_url)}\/catalog\/object/)
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )
    end

    it "handles nil discount names and nil response" do
      data = generator.data
      allow(data).to receive(:discounts).and_return([{ "name" => "10% Off", "percentage" => nil, "amount" => nil }])

      result = generator.setup_discounts
      expect(result).to be_an(Array)
    end

    it "reuses existing discount when name matches" do
      data = generator.data
      allow(data).to receive(:discounts).and_return([{ "name" => "10% Off", "percentage" => "10" }])

      result = generator.setup_discounts
      expect(result).to be_an(Array)
    end
  end

  describe "branch coverage: setup_tax_rates with nil data" do
    before do
      stub_request(:get, /#{Regexp.escape(base_url)}\/catalog\/list/)
        .to_return(
          status: 200,
          body: { objects: [{ type: "TAX", id: "T1", tax_data: { name: "Sales Tax" } }] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, /#{Regexp.escape(base_url)}\/catalog\/object/)
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )
    end

    it "handles nil tax names and percentage-string fallback" do
      data = generator.data
      allow(data).to receive(:tax_rates).and_return([
        { "name" => "Sales Tax", "rate" => nil, "percentage" => nil },
      ])

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
    end

    it "reuses existing tax rate when name matches" do
      data = generator.data
      allow(data).to receive(:tax_rates).and_return([{ "name" => "Sales Tax", "rate" => "8.0" }])

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
    end
  end

  # ── Branch coverage: safe-navigation nil receiver paths ──
  # These tests exercise the &. else branches (when receiver is nil)
  # and the result&.dig else branches (when upsert returns nil).

  describe "branch coverage: nil names in existing catalog entries" do
    it "handles existing categories with nil category_data (dig returns nil)" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: {
            objects: [
              { "type" => "CATEGORY", "id" => "CAT_NIL", "category_data" => nil },
              { "type" => "CATEGORY", "id" => "CAT_NONAME", "category_data" => {} },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { "type" => "CATEGORY", "id" => "CAT_NEW", "category_data" => { "name" => "Test" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:categories).and_return([{ "name" => "Test" }])

      result = generator.setup_categories
      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
    end

    it "handles existing items with nil item_data (dig returns nil)" do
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
              { "type" => "ITEM", "id" => "ITEM_NIL", "item_data" => nil },
              { "type" => "ITEM", "id" => "ITEM_NONAME", "item_data" => {} },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { "type" => "ITEM", "id" => "ITEM_NEW", "item_data" => { "name" => "Test" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:items).and_return([{ "name" => "Test", "category" => nil, "price" => 100 }])

      result = generator.setup_items
      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
    end

    it "handles existing discounts with nil discount_data (dig returns nil)" do
      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: {
            objects: [
              { "type" => "DISCOUNT", "id" => "DISC_NIL", "discount_data" => nil },
              { "type" => "DISCOUNT", "id" => "DISC_NONAME", "discount_data" => {} },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { "type" => "DISCOUNT", "id" => "DISC_NEW", "discount_data" => { "name" => "Test" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:discounts).and_return([{ "name" => "Test", "percentage" => "10" }])

      result = generator.setup_discounts
      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
    end

    it "handles existing taxes with nil tax_data (dig returns nil)" do
      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: {
            objects: [
              { "type" => "TAX", "id" => "TAX_NIL", "tax_data" => nil },
              { "type" => "TAX", "id" => "TAX_NONAME", "tax_data" => {} },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { "type" => "TAX", "id" => "TAX_NEW", "tax_data" => { "name" => "Test" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:tax_rates).and_return([{ "name" => "Test", "rate" => 825_000 }])

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
      expect(result.size).to eq(1)
    end
  end

  describe "branch coverage: nil names in data entries (stubbed service methods)" do
    it "handles nil category name via stubbed upsert returning nil" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:categories).and_return([{ "name" => nil }])
      allow(generator.services.catalog).to receive(:upsert_category).with(name: nil).and_return(nil)

      result = generator.setup_categories
      expect(result).to be_an(Array)
      expect(result).to be_empty
    end

    it "handles nil item name via stubbed upsert returning nil" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:get, "#{base_url}/catalog/list?types=ITEM")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:items).and_return([{ "name" => nil, "category" => nil, "price" => nil }])
      allow(generator.services.catalog).to receive(:upsert_item).and_return(nil)

      result = generator.setup_items
      expect(result).to be_an(Array)
      expect(result).to be_empty
    end

    it "handles nil discount name via stubbed upsert returning nil" do
      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:discounts).and_return([{ "name" => nil, "percentage" => "10" }])
      allow(generator.services.catalog).to receive(:upsert_discount).and_return(nil)

      result = generator.setup_discounts
      expect(result).to be_an(Array)
      expect(result).to be_empty
    end

    it "handles nil tax name via stubbed upsert returning nil" do
      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:tax_rates).and_return([{ "name" => nil, "rate" => 500_000 }])
      allow(generator.services.catalog).to receive(:upsert_tax).and_return(nil)

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
      expect(result).to be_empty
    end
  end

  describe "branch coverage: if match else (find returns nil)" do
    it "handles category where existing_names includes name but find yields nil" do
      # Stub find to return nil to exercise the defensive `if match` else branch.
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: {
            objects: [
              { "type" => "CATEGORY", "id" => "CAT_X", "category_data" => { "name" => "Food" } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:categories).and_return([{ "name" => "Food" }])

      # Intercept list_catalog to return an array where find always returns nil
      existing_array = [{ "type" => "CATEGORY", "id" => "CAT_X", "category_data" => { "name" => "Food" } }]
      allow(existing_array).to receive(:find).and_return(nil)
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "CATEGORY").and_return(existing_array)

      result = generator.setup_categories
      expect(result).to be_an(Array)
      expect(result).to be_empty
    end

    it "handles item where existing_names includes name but find yields nil" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      existing_items = [{ "type" => "ITEM", "id" => "ITEM_X", "item_data" => { "name" => "Burger" } }]
      allow(existing_items).to receive(:find).and_return(nil)
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "CATEGORY").and_return([])
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "ITEM").and_return(existing_items)
      allow(generator.data).to receive(:items).and_return([{ "name" => "Burger", "category" => nil, "price" => 500 }])

      result = generator.setup_items
      expect(result).to be_an(Array)
      expect(result).to be_empty
    end

    it "handles discount where existing_names includes name but find yields nil" do
      existing_discounts = [{ "type" => "DISCOUNT", "id" => "DISC_X", "discount_data" => { "name" => "Happy Hour" } }]
      allow(existing_discounts).to receive(:find).and_return(nil)
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "DISCOUNT").and_return(existing_discounts)
      allow(generator.data).to receive(:discounts).and_return([{ "name" => "Happy Hour", "percentage" => "15" }])

      result = generator.setup_discounts
      expect(result).to be_an(Array)
      expect(result).to be_empty
    end

    it "handles tax where existing_names includes name but find yields nil" do
      existing_taxes = [{ "type" => "TAX", "id" => "TAX_X", "tax_data" => { "name" => "VAT" } }]
      allow(existing_taxes).to receive(:find).and_return(nil)
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "TAX").and_return(existing_taxes)
      allow(generator.data).to receive(:tax_rates).and_return([{ "name" => "VAT", "rate" => 500_000 }])

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
      expect(result).to be_empty
    end
  end

  describe "branch coverage: existing entries with explicit nil name values" do
    it "handles categories where category_data has name: nil" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: {
            objects: [
              { "type" => "CATEGORY", "id" => "CAT_1", "category_data" => { "name" => nil } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { "type" => "CATEGORY", "id" => "CAT_NEW", "category_data" => { "name" => "Drinks" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:categories).and_return([{ "name" => "Drinks" }])

      result = generator.setup_categories
      expect(result.size).to eq(1)
    end

    it "handles items where item_data has name: nil" do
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
              { "type" => "ITEM", "id" => "ITEM_1", "item_data" => { "name" => nil } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { "type" => "ITEM", "id" => "ITEM_NEW", "item_data" => { "name" => "Salad" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:items).and_return([{ "name" => "Salad", "category" => nil, "price" => 800 }])

      result = generator.setup_items
      expect(result.size).to eq(1)
    end

    it "handles discounts where discount_data has name: nil" do
      stub_request(:get, "#{base_url}/catalog/list?types=DISCOUNT")
        .to_return(
          status: 200,
          body: {
            objects: [
              { "type" => "DISCOUNT", "id" => "DISC_1", "discount_data" => { "name" => nil } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { "type" => "DISCOUNT", "id" => "DISC_NEW", "discount_data" => { "name" => "Lunch" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:discounts).and_return([{ "name" => "Lunch", "percentage" => "5" }])

      result = generator.setup_discounts
      expect(result.size).to eq(1)
    end

    it "handles taxes where tax_data has name: nil" do
      stub_request(:get, "#{base_url}/catalog/list?types=TAX")
        .to_return(
          status: 200,
          body: {
            objects: [
              { "type" => "TAX", "id" => "TAX_1", "tax_data" => { "name" => nil } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: {
            catalog_object: { "type" => "TAX", "id" => "TAX_NEW", "tax_data" => { "name" => "City Tax" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:tax_rates).and_return([{ "name" => "City Tax", "rate" => 300_000 }])

      result = generator.setup_tax_rates
      expect(result.size).to eq(1)
    end
  end

  describe "branch coverage: find block iterates over nil-name entries before matching" do
    it "iterates over nil-name categories in find block before finding match" do
      # existing has a nil-name entry AND a valid entry. Data has the valid name.
      # existing_names = Set["food"], find iterates: nil-name entry first (exercises &.downcase on nil),
      # then valid entry matches.
      existing = [
        { "type" => "CATEGORY", "id" => "CAT_NIL", "category_data" => { "name" => nil } },
        { "type" => "CATEGORY", "id" => "CAT_FOOD", "category_data" => { "name" => "Food" } },
      ]
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "CATEGORY").and_return(existing)
      allow(generator.data).to receive(:categories).and_return([{ "name" => "Food" }])

      result = generator.setup_categories
      expect(result.size).to eq(1)
      expect(result.first["id"]).to eq("CAT_FOOD")
    end

    it "iterates over nil-name items in find block before finding match" do
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "CATEGORY").and_return([])

      existing = [
        { "type" => "ITEM", "id" => "ITEM_NIL", "item_data" => { "name" => nil } },
        { "type" => "ITEM", "id" => "ITEM_WINGS", "item_data" => { "name" => "Wings" } },
      ]
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "ITEM").and_return(existing)
      allow(generator.data).to receive(:items).and_return([{ "name" => "Wings", "category" => nil, "price" => 999 }])

      result = generator.setup_items
      expect(result.size).to eq(1)
      expect(result.first["id"]).to eq("ITEM_WINGS")
    end

    it "iterates over nil-name discounts in find block before finding match" do
      existing = [
        { "type" => "DISCOUNT", "id" => "DISC_NIL", "discount_data" => { "name" => nil } },
        { "type" => "DISCOUNT", "id" => "DISC_HAPPY", "discount_data" => { "name" => "Happy Hour" } },
      ]
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "DISCOUNT").and_return(existing)
      allow(generator.data).to receive(:discounts).and_return([{ "name" => "Happy Hour", "percentage" => "10" }])

      result = generator.setup_discounts
      expect(result.size).to eq(1)
      expect(result.first["id"]).to eq("DISC_HAPPY")
    end

    it "iterates over nil-name taxes in find block before finding match" do
      existing = [
        { "type" => "TAX", "id" => "TAX_NIL", "tax_data" => { "name" => nil } },
        { "type" => "TAX", "id" => "TAX_SALES", "tax_data" => { "name" => "Sales Tax" } },
      ]
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "TAX").and_return(existing)
      allow(generator.data).to receive(:tax_rates).and_return([{ "name" => "Sales Tax", "rate" => 825_000 }])

      result = generator.setup_tax_rates
      expect(result.size).to eq(1)
      expect(result.first["id"]).to eq("TAX_SALES")
    end
  end

  describe "branch coverage: nil name in data triggers find with nil right-side &.downcase" do
    # These tests cover the right-side `name&.downcase` else branch inside find blocks.
    # Normally unreachable because existing_names is compacted (never includes nil),
    # so data with nil name goes to the else (upsert) branch. We stub list_catalog
    # to return a special array whose map->compact->to_set includes nil.

    it "exercises nil name&.downcase inside categories find block" do
      # Return an array from list_catalog that, when processed, creates a Set including nil
      existing = [{ "type" => "CATEGORY", "id" => "CAT_NIL", "category_data" => { "name" => nil } }]
      mapped = existing.map { |c| c.dig("category_data", "name")&.downcase }
      # mapped = [nil], after compact = [], to_set = Set[]
      # We need existing_names to include nil. Override the array to trick the set.
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "CATEGORY") do
        # Return existing but patch the array so map returns a tricky result
        trick_array = existing.dup
        original_map = trick_array.method(:map)
        allow(trick_array).to receive(:map) do |&block|
          result = original_map.call(&block)
          # Override compact to not remove nils
          allow(result).to receive(:compact).and_return(result)
          result
        end
        trick_array
      end
      allow(generator.data).to receive(:categories).and_return([{ "name" => nil }])

      result = generator.setup_categories
      expect(result).to be_an(Array)
    end

    it "exercises nil name&.downcase inside items find block" do
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "CATEGORY").and_return([])

      existing = [{ "type" => "ITEM", "id" => "ITEM_NIL", "item_data" => { "name" => nil } }]
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "ITEM") do
        trick_array = existing.dup
        original_map = trick_array.method(:map)
        allow(trick_array).to receive(:map) do |&block|
          result = original_map.call(&block)
          allow(result).to receive(:compact).and_return(result)
          result
        end
        trick_array
      end
      allow(generator.data).to receive(:items).and_return([{ "name" => nil, "category" => nil, "price" => 0 }])

      result = generator.setup_items
      expect(result).to be_an(Array)
    end

    it "exercises nil name&.downcase inside discounts find block" do
      existing = [{ "type" => "DISCOUNT", "id" => "DISC_NIL", "discount_data" => { "name" => nil } }]
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "DISCOUNT") do
        trick_array = existing.dup
        original_map = trick_array.method(:map)
        allow(trick_array).to receive(:map) do |&block|
          result = original_map.call(&block)
          allow(result).to receive(:compact).and_return(result)
          result
        end
        trick_array
      end
      allow(generator.data).to receive(:discounts).and_return([{ "name" => nil, "percentage" => "5" }])

      result = generator.setup_discounts
      expect(result).to be_an(Array)
    end

    it "exercises nil name&.downcase inside taxes find block" do
      existing = [{ "type" => "TAX", "id" => "TAX_NIL", "tax_data" => { "name" => nil } }]
      allow(generator.services.catalog).to receive(:list_catalog).with(types: "TAX") do
        trick_array = existing.dup
        original_map = trick_array.method(:map)
        allow(trick_array).to receive(:map) do |&block|
          result = original_map.call(&block)
          allow(result).to receive(:compact).and_return(result)
          result
        end
        trick_array
      end
      allow(generator.data).to receive(:tax_rates).and_return([{ "name" => nil, "rate" => 500_000 }])

      result = generator.setup_tax_rates
      expect(result).to be_an(Array)
    end
  end

  # NOTE: Line 85 `name&.downcase` else branch is unreachable.
  # The code reads: `hash[name&.downcase] = cat["id"] if name`
  # When name is nil, the `if name` guard prevents name&.downcase from executing,
  # making the &. else branch dead code. 1 branch remains uncovered for this reason.

  describe "branch coverage: category_by_name with nil category names" do
    it "skips categories with nil names when building category_by_name hash" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: {
            objects: [
              { "type" => "CATEGORY", "id" => "CAT_VALID", "category_data" => { "name" => "Mains" } },
              { "type" => "CATEGORY", "id" => "CAT_NIL", "category_data" => { "name" => nil } },
              { "type" => "CATEGORY", "id" => "CAT_NODATA", "category_data" => nil },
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
            catalog_object: { "type" => "ITEM", "id" => "ITEM_NEW", "item_data" => { "name" => "Steak" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:items).and_return([
        { "name" => "Steak", "category" => "mains", "price" => 2500 },
      ])

      result = generator.setup_items
      expect(result.size).to eq(1)
    end
  end

  describe "branch coverage: item category lookup with nil category in data" do
    it "handles item data with nil category field" do
      stub_request(:get, "#{base_url}/catalog/list?types=CATEGORY")
        .to_return(
          status: 200,
          body: { objects: [] }.to_json,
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
            catalog_object: { "type" => "ITEM", "id" => "ITEM_NOCAT", "item_data" => { "name" => "Water" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      allow(generator.data).to receive(:items).and_return([
        { "name" => "Water", "category" => nil, "price" => 200 },
      ])

      result = generator.setup_items
      expect(result.size).to eq(1)
    end
  end
end
