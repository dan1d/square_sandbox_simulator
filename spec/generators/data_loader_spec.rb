# frozen_string_literal: true

require "spec_helper"

# DataLoader does not exist yet in the Square gem, but will mirror the Clover
# gem's Generators::DataLoader. These specs define the expected contract and
# will drive the implementation.

RSpec.describe "SquareSandboxSimulator::Generators::DataLoader" do
  # Guard: skip the entire file when the class hasn't been created yet
  before do
    unless defined?(SquareSandboxSimulator::Generators::DataLoader)
      skip "DataLoader not yet implemented"
    end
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
