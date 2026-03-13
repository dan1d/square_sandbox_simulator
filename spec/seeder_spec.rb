# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Seeder, :db do
  before { stub_square_credentials }

  describe ".seed!" do
    it "delegates to an instance" do
      counts = described_class.seed!(business_type: :food_truck)

      expect(counts).to be_a(Hash)
      expect(counts[:business_types]).to eq(1)
      expect(counts[:categories]).to eq(described_class::CATEGORY_COUNTS[:food_truck])
      expect(counts[:items]).to eq(described_class::SEED_MAP[:food_truck].values.flatten.size)
    end

    it "seeds a single business type when specified" do
      counts = described_class.seed!(business_type: :pizzeria)

      expect(counts[:business_types]).to eq(1)
      expect(counts[:categories]).to eq(described_class::CATEGORY_COUNTS[:pizzeria])

      expect(SquareSandboxSimulator::Models::BusinessType.count).to eq(1)
      expect(SquareSandboxSimulator::Models::BusinessType.first.key).to eq("pizzeria")
    end

    it "accepts a string business_type" do
      counts = described_class.seed!(business_type: "fine_dining")

      expect(counts[:business_types]).to eq(1)
      expect(SquareSandboxSimulator::Models::BusinessType.first.key).to eq("fine_dining")
    end

    it "seeds all business types when business_type is nil" do
      counts = described_class.seed!

      expect(counts[:business_types]).to eq(described_class::TOTAL_BUSINESS_TYPES)
      expect(counts[:categories]).to eq(described_class::TOTAL_CATEGORIES)
      expect(counts[:items]).to eq(described_class::TOTAL_ITEMS)

      expect(SquareSandboxSimulator::Models::BusinessType.count).to eq(described_class::TOTAL_BUSINESS_TYPES)
    end

    it "raises ArgumentError for an unknown business type" do
      expect do
        described_class.seed!(business_type: :underwater_basket_weaving)
      end.to raise_error(ArgumentError, /Unknown business type: underwater_basket_weaving/)
    end
  end

  describe "idempotency" do
    it "does not create duplicates when seeded twice" do
      described_class.seed!(business_type: :bar_nightclub)
      first_bt_count = SquareSandboxSimulator::Models::BusinessType.count
      first_cat_count = SquareSandboxSimulator::Models::Category.count
      first_item_count = SquareSandboxSimulator::Models::Item.count

      counts = described_class.seed!(business_type: :bar_nightclub)

      expect(SquareSandboxSimulator::Models::BusinessType.count).to eq(first_bt_count)
      expect(SquareSandboxSimulator::Models::Category.count).to eq(first_cat_count)
      expect(SquareSandboxSimulator::Models::Item.count).to eq(first_item_count)
      expect(counts[:created]).to eq(0)
      expect(counts[:found]).to be > 0
    end

    it "reports created counts on first seed and found counts on second" do
      first = described_class.seed!(business_type: :retail_clothing)
      expect(first[:created]).to be > 0
      expect(first[:found]).to eq(0)

      second = described_class.seed!(business_type: :retail_clothing)
      expect(second[:created]).to eq(0)
      expect(second[:found]).to eq(first[:created])
    end
  end

  describe "duplicate traits (cafe_bakery)" do
    it "creates duplicate categories and items for cafe_bakery" do
      counts = described_class.seed!(business_type: :cafe_bakery)

      expect(counts[:business_types]).to eq(1)
      expect(counts[:categories]).to eq(described_class::CATEGORY_COUNTS[:cafe_bakery])
      expect(counts[:items]).to eq(described_class::SEED_MAP[:cafe_bakery].values.flatten.size)

      # Duplicate category names should exist
      bt = SquareSandboxSimulator::Models::BusinessType.find_by!(key: "cafe_bakery")
      cat_names = bt.categories.pluck(:name)
      # coffee_espresso and coffee_espresso_dup should both produce "Coffee & Espresso"
      coffee_cats = cat_names.select { |n| n.include?("Coffee") }
      expect(coffee_cats.size).to be >= 2
    end

    it "is idempotent even for duplicate traits" do
      described_class.seed!(business_type: :cafe_bakery)
      cat_count = SquareSandboxSimulator::Models::Category.count
      item_count = SquareSandboxSimulator::Models::Item.count

      described_class.seed!(business_type: :cafe_bakery)

      expect(SquareSandboxSimulator::Models::Category.count).to eq(cat_count)
      expect(SquareSandboxSimulator::Models::Item.count).to eq(item_count)
    end
  end

  describe "SEED_MAP constants" do
    it "has consistent CATEGORY_COUNTS" do
      described_class::SEED_MAP.each do |bt_trait, cats|
        expect(described_class::CATEGORY_COUNTS[bt_trait]).to eq(cats.size)
      end
    end

    it "has consistent ITEM_COUNTS" do
      described_class::SEED_MAP.each_value do |cats|
        cats.each do |cat_trait, items|
          expect(described_class::ITEM_COUNTS[cat_trait]).to eq(items.size)
        end
      end
    end

    it "has correct TOTAL_BUSINESS_TYPES" do
      expect(described_class::TOTAL_BUSINESS_TYPES).to eq(described_class::SEED_MAP.size)
    end

    it "has correct TOTAL_CATEGORIES" do
      expect(described_class::TOTAL_CATEGORIES).to eq(described_class::SEED_MAP.values.sum(&:size))
    end

    it "has correct TOTAL_ITEMS" do
      expect(described_class::TOTAL_ITEMS).to eq(described_class::SEED_MAP.values.flat_map(&:values).flatten.size)
    end
  end

  describe "individual record creation" do
    it "creates business types with correct attributes from factory" do
      described_class.seed!(business_type: :restaurant)

      bt = SquareSandboxSimulator::Models::BusinessType.find_by!(key: "restaurant")
      expect(bt.name).to be_a(String)
      expect(bt.name).not_to be_empty
    end

    it "creates categories with correct business_type association" do
      described_class.seed!(business_type: :salon_spa)

      bt = SquareSandboxSimulator::Models::BusinessType.find_by!(key: "salon_spa")
      expect(bt.categories.count).to eq(described_class::CATEGORY_COUNTS[:salon_spa])
      bt.categories.each do |cat|
        expect(cat.business_type_id).to eq(bt.id)
      end
    end

    it "creates items with correct category association" do
      described_class.seed!(business_type: :retail_general)

      bt = SquareSandboxSimulator::Models::BusinessType.find_by!(key: "retail_general")
      bt.categories.each do |cat|
        cat_trait = described_class::SEED_MAP[:retail_general].keys.find do |trait|
          FactoryBot.attributes_for(:category, trait)[:name] == cat.name
        end
        next unless cat_trait

        expected_items = described_class::SEED_MAP[:retail_general][cat_trait].size
        expect(cat.items.count).to eq(expected_items)
      end
    end
  end
end
