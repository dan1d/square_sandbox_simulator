# frozen_string_literal: true

require "spec_helper"

# DataLoader does not exist yet in the Square gem, but will mirror the Clover
# gem's Generators::DataLoader. These specs define the expected contract and
# will drive the implementation.

RSpec.describe "SquareSandboxSimulator::Generators::DataLoader" do
  # Guard: skip the entire file when the class hasn't been created yet
  before do
    skip "DataLoader not yet implemented" unless defined?(SquareSandboxSimulator::Generators::DataLoader)
  end

  let(:data_dir) { File.join(SquareSandboxSimulator.root, "lib", "square_sandbox_simulator", "data") }

  describe "#initialize" do
    it "defaults to :restaurant business type" do
      loader = SquareSandboxSimulator::Generators::DataLoader.new
      expect(loader.business_type).to eq(:restaurant)
    end

    it "accepts a custom business type" do
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :cafe_bakery)
      expect(loader.business_type).to eq(:cafe_bakery)
    end
  end

  describe "#categories" do
    it "loads categories from JSON when DB is not connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      categories = loader.categories
      expect(categories).to be_an(Array)
      expect(categories).not_to be_empty
      expect(categories.first).to have_key("name")
    end

    it "returns categories with name and sort_order keys" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      cat = loader.categories.first
      expect(cat).to have_key("name")
      expect(cat).to have_key("sort_order")
    end
  end

  describe "#items" do
    it "loads items from JSON when DB is not connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      items = loader.items
      expect(items).to be_an(Array)
      expect(items).not_to be_empty
      expect(items.first).to have_key("name")
      expect(items.first).to have_key("price")
    end

    it "items include category name" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      item = loader.items.first
      expect(item).to have_key("category")
    end
  end

  describe "#tenders" do
    it "loads tenders from JSON" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      tenders = loader.tenders
      expect(tenders).to be_an(Array)
      expect(tenders).not_to be_empty
    end
  end

  describe "#discounts" do
    it "loads discounts from JSON" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      discounts = loader.discounts
      expect(discounts).to be_an(Array)
    end
  end

  describe "#modifiers" do
    it "loads modifiers from JSON" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      modifiers = loader.modifiers
      expect(modifiers).to be_an(Array)
    end
  end

  describe "#data_source" do
    it "returns :json when no DB is connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new
      expect(loader.data_source).to eq(:json)
    end

    it "returns :db when DB is connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)
      loader = SquareSandboxSimulator::Generators::DataLoader.new
      expect(loader.data_source).to eq(:db)
    end
  end

  describe "#items_for_category" do
    it "filters items by category name" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      appetizers = loader.items_for_category("Appetizers")
      expect(appetizers).to be_an(Array)
      appetizers.each do |item|
        expect(item["category"]).to eq("Appetizers")
      end
    end
  end

  describe "#tax_rates" do
    it "loads tax rates from JSON when DB is not connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      rates = loader.tax_rates
      expect(rates).to be_an(Array)
      expect(rates).not_to be_empty
      expect(rates.first).to have_key("name")
      expect(rates.first).to have_key("rate")
    end

    it "returns empty array when data file is missing" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :nonexistent)

      expect(loader.tax_rates).to eq([])
    end
  end

  describe "#category_tax_mapping" do
    it "loads category tax mapping from JSON when DB is not connected" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      mapping = loader.category_tax_mapping
      expect(mapping).to be_a(Hash)
      expect(mapping).not_to be_empty
      expect(mapping).to have_key("Appetizers")
    end

    it "returns empty hash when data file is missing" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :nonexistent)

      expect(loader.category_tax_mapping).to eq({})
    end
  end

  describe "#coupon_codes" do
    it "loads coupon codes from JSON" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      coupons = loader.coupon_codes
      expect(coupons).to be_an(Array)
      expect(coupons).not_to be_empty
      expect(coupons.first).to have_key("code")
      expect(coupons.first).to have_key("active")
    end

    it "returns empty array when data file is missing" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :nonexistent)

      expect(loader.coupon_codes).to eq([])
    end
  end

  describe "#modifiers" do
    it "returns empty array when data file is missing" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :nonexistent)

      expect(loader.modifiers).to eq([])
    end
  end

  describe "#discounts_by_type" do
    it "filters discounts by type" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      time_based = loader.discounts_by_type("time_based")
      expect(time_based).to be_an(Array)
      time_based.each { |d| expect(d["type"]).to eq("time_based") }
    end
  end

  describe "#time_based_discounts" do
    it "returns only time-based discounts" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      discounts = loader.time_based_discounts
      expect(discounts).to be_an(Array)
      discounts.each { |d| expect(d["type"]).to eq("time_based") }
    end
  end

  describe "#line_item_discounts" do
    it "returns discounts with type starting with line_item" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      discounts = loader.line_item_discounts
      expect(discounts).to be_an(Array)
      discounts.each { |d| expect(d["type"]).to start_with("line_item") }
    end
  end

  describe "#loyalty_discounts" do
    it "returns only loyalty discounts" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      discounts = loader.loyalty_discounts
      expect(discounts).to be_an(Array)
      discounts.each { |d| expect(d["type"]).to eq("loyalty") }
    end
  end

  describe "#threshold_discounts" do
    it "returns only threshold discounts" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      discounts = loader.threshold_discounts
      expect(discounts).to be_an(Array)
      discounts.each { |d| expect(d["type"]).to eq("threshold") }
    end
  end

  describe "#active_coupon_codes" do
    it "returns only active coupon codes" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      active = loader.active_coupon_codes
      expect(active).to be_an(Array)
      active.each { |c| expect(c["active"]).to be true }
    end

    it "excludes inactive coupon codes" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      all_codes = loader.coupon_codes
      active_codes = loader.active_coupon_codes
      expect(active_codes.size).to be < all_codes.size
    end
  end

  describe "#find_coupon" do
    it "finds a coupon by code (case insensitive)" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      coupon = loader.find_coupon("save10")
      expect(coupon).not_to be_nil
      expect(coupon["code"]).to eq("SAVE10")
    end

    it "returns nil for unknown coupon code" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      expect(loader.find_coupon("NONEXISTENT")).to be_nil
    end
  end

  describe "JSON loading (private)" do
    it "raises Error when data file does not exist" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :nonexistent)

      expect { loader.categories }.to raise_error(SquareSandboxSimulator::Error, /Data file not found/)
    end

    it "caches loaded data (memoization)" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      first_call = loader.categories
      second_call = loader.categories
      expect(first_call).to equal(second_call) # same object identity
    end
  end

  describe "branch coverage: discounts_by_type with unknown type" do
    it "returns empty array for unknown discount type" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      result = loader.discounts_by_type("completely_unknown_type")
      expect(result).to eq([])
    end
  end

  describe "branch coverage: line_item_discounts with nil type" do
    it "handles discounts where type is nil (safe navigation)" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      # Inject a discount with nil type to exercise the &.start_with? branch
      allow(loader).to receive(:discounts).and_return([
                                                        { "name" => "No Type Discount", "type" => nil },
                                                        { "name" => "Valid", "type" => "line_item_percentage" },
                                                      ])

      result = loader.line_item_discounts
      expect(result.size).to eq(1)
      expect(result.first["name"]).to eq("Valid")
    end
  end

  describe "branch coverage: find_coupon and active_coupon_codes when coupons missing" do
    it "find_coupon returns nil when coupon_codes file is missing" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :nonexistent)

      # coupon_codes rescues Error and returns [], so find_coupon returns nil
      expect(loader.find_coupon("ANYTHING")).to be_nil
    end

    it "active_coupon_codes returns empty when coupon_codes file is missing" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :nonexistent)

      expect(loader.active_coupon_codes).to eq([])
    end
  end

  describe "branch coverage: DB query fallbacks" do
    before do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)
    end

    it "categories_from_db falls back to JSON when business type not found" do
      bt_class = class_double(SquareSandboxSimulator::Models::BusinessType).as_stubbed_const
      allow(bt_class).to receive(:find_by).and_return(nil)

      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)
      categories = loader.categories
      expect(categories).to be_an(Array)
      expect(categories).not_to be_empty
    end

    it "items_from_db falls back to JSON when business type not found" do
      bt_class = class_double(SquareSandboxSimulator::Models::BusinessType).as_stubbed_const
      allow(bt_class).to receive(:find_by).and_return(nil)

      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)
      items = loader.items
      expect(items).to be_an(Array)
      expect(items).not_to be_empty
    end

    it "category_tax_mapping_from_db falls back to JSON when business type not found" do
      bt_class = class_double(SquareSandboxSimulator::Models::BusinessType).as_stubbed_const
      allow(bt_class).to receive(:find_by).and_return(nil)

      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)
      mapping = loader.category_tax_mapping
      expect(mapping).to be_a(Hash)
      expect(mapping).not_to be_empty
    end

    it "category_tax_mapping_from_db falls back to JSON when mapping is empty" do
      bt_class = class_double(SquareSandboxSimulator::Models::BusinessType).as_stubbed_const
      fake_bt = double("business_type")
      allow(bt_class).to receive(:find_by).and_return(fake_bt)

      # categories returns a relation with no tax_group data
      fake_categories = double("categories_relation")
      allow(fake_bt).to receive(:categories).and_return(fake_categories)
      allow(fake_categories).to receive_messages(where: fake_categories, not: fake_categories)
      allow(fake_categories).to receive(:find_each) # yields nothing -> empty mapping

      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)
      mapping = loader.category_tax_mapping
      expect(mapping).to be_a(Hash)
      expect(mapping).not_to be_empty
    end
  end

  describe "branch coverage: items_from_db optional fields" do
    before do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)
    end

    it "includes optional fields (sku, variants, unit, metadata) when present" do
      bt_class = class_double(SquareSandboxSimulator::Models::BusinessType).as_stubbed_const
      item_class = class_double(SquareSandboxSimulator::Models::Item).as_stubbed_const

      fake_bt = double("business_type")
      allow(bt_class).to receive(:find_by).and_return(fake_bt)

      fake_category = double("category", name: "Appetizers")
      fake_item = double("item",
                         name: "Wings",
                         price: 1299,
                         category: fake_category,
                         sku: "SKU001",
                         variants: [{ "name" => "Large" }],
                         unit: "each",
                         metadata: { "spicy" => true })
      allow(fake_item).to receive_messages(sku: "SKU001", variants: [{ "name" => "Large" }], unit: "each", metadata: { "spicy" => true })

      fake_relation = double("item_relation")
      allow(item_class).to receive(:active).and_return(fake_relation)
      allow(fake_relation).to receive_messages(for_business_type: fake_relation, includes: fake_relation, order: fake_relation)
      allow(fake_relation).to receive(:map).and_yield(fake_item).and_return([])

      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      # We need the map to actually build the hash, so let's use a real approach
      allow(fake_relation).to receive(:map) do |&block|
        [block.call(fake_item)]
      end

      items = loader.items
      expect(items.first["sku"]).to eq("SKU001")
    end

    it "omits optional fields when not present" do
      bt_class = class_double(SquareSandboxSimulator::Models::BusinessType).as_stubbed_const
      item_class = class_double(SquareSandboxSimulator::Models::Item).as_stubbed_const

      fake_bt = double("business_type")
      allow(bt_class).to receive(:find_by).and_return(fake_bt)

      fake_category = double("category", name: "Appetizers")
      fake_item = double("item",
                         name: "Wings",
                         price: 1299,
                         category: fake_category,
                         sku: nil,
                         variants: nil,
                         unit: nil,
                         metadata: nil)

      fake_relation = double("item_relation")
      allow(item_class).to receive(:active).and_return(fake_relation)
      allow(fake_relation).to receive_messages(for_business_type: fake_relation, includes: fake_relation, order: fake_relation)
      allow(fake_relation).to receive(:map) do |&block|
        [block.call(fake_item)]
      end

      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)
      items = loader.items
      expect(items.first).not_to have_key("sku")
      expect(items.first).not_to have_key("variants")
      expect(items.first).not_to have_key("unit")
      expect(items.first).not_to have_key("metadata")
    end
  end

  describe "branch coverage: load_json memoization" do
    it "memoizes items across multiple calls" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      first = loader.items
      second = loader.items
      expect(first).to equal(second)
    end

    it "memoizes discounts across multiple calls" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      first = loader.discounts
      second = loader.discounts
      expect(first).to equal(second)
    end

    it "memoizes tenders across multiple calls" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      first = loader.tenders
      second = loader.tenders
      expect(first).to equal(second)
    end

    it "memoizes tax_rates across multiple calls" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      first = loader.tax_rates
      second = loader.tax_rates
      expect(first).to equal(second)
    end

    it "memoizes category_tax_mapping across multiple calls" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)

      first = loader.category_tax_mapping
      second = loader.category_tax_mapping
      expect(first).to equal(second)
    end
  end

  describe "branch coverage: categories_from_db with business type found" do
    before do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)
    end

    it "returns categories from DB when business type exists" do
      bt_class = class_double(SquareSandboxSimulator::Models::BusinessType).as_stubbed_const

      fake_bt = double("business_type")
      allow(bt_class).to receive(:find_by).and_return(fake_bt)

      fake_category = double("category", name: "Appetizers", sort_order: 1, description: "Starters")
      fake_categories = double("categories_relation")
      allow(fake_bt).to receive(:categories).and_return(fake_categories)
      allow(fake_categories).to receive(:sorted).and_return([fake_category])

      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)
      categories = loader.categories

      expect(categories).to eq([{ "name" => "Appetizers", "sort_order" => 1, "description" => "Starters" }])
    end
  end

  describe "branch coverage: category_tax_mapping_from_db with non-empty mapping" do
    before do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(true)
    end

    it "returns DB mapping when categories have tax_group data" do
      bt_class = class_double(SquareSandboxSimulator::Models::BusinessType).as_stubbed_const

      fake_bt = double("business_type")
      allow(bt_class).to receive(:find_by).and_return(fake_bt)

      fake_category = double("category", name: "Appetizers", tax_group: "food_tax")
      fake_categories = double("categories_relation")
      allow(fake_bt).to receive(:categories).and_return(fake_categories)
      allow(fake_categories).to receive_messages(where: fake_categories, not: fake_categories)
      allow(fake_categories).to receive(:find_each).and_yield(fake_category)

      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :restaurant)
      mapping = loader.category_tax_mapping

      expect(mapping).to eq({ "Appetizers" => ["food_tax"] })
    end
  end

  describe "multiple business types" do
    it "loads cafe_bakery data" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :cafe_bakery)

      categories = loader.categories
      expect(categories).to be_an(Array)
      expect(categories).not_to be_empty
    end

    it "loads salon_spa data" do
      allow(SquareSandboxSimulator::Database).to receive(:connected?).and_return(false)
      loader = SquareSandboxSimulator::Generators::DataLoader.new(business_type: :salon_spa)

      categories = loader.categories
      expect(categories).to be_an(Array)
      expect(categories).not_to be_empty
    end
  end
end
