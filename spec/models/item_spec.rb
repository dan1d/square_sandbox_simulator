# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Models::Item, :db do
  describe "validations" do
    it "requires name" do
      item = build(:item, name: nil)
      expect(item).not_to be_valid
      expect(item.errors[:name]).to include("can't be blank")
    end

    it "requires price" do
      item = build(:item, price: nil)
      expect(item).not_to be_valid
      expect(item.errors[:price]).to include("can't be blank")
    end

    it "requires price to be a non-negative integer" do
      expect(build(:item, price: -1)).not_to be_valid
      expect(build(:item, price: 0)).to be_valid
      expect(build(:item, price: 999)).to be_valid
    end

    it "rejects non-integer price" do
      expect(build(:item, price: 9.99)).not_to be_valid
    end

    it "allows duplicate names (mirrors real Square merchants)" do
      cat = create(:category, :appetizers)
      create(:item, name: "Wings", price: 1299, category: cat)
      dup = build(:item, name: "Wings", price: 999, category: cat)
      expect(dup).to be_valid
    end
  end

  describe "associations" do
    it "belongs_to category" do
      item = create(:item, :buffalo_wings)
      expect(item.category).to be_a(SquareSandboxSimulator::Models::Category)
    end
  end

  describe "scopes" do
    let!(:bt) { create(:business_type, :restaurant) }
    let!(:cat) { create(:category, :appetizers, business_type: bt) }

    before do
      create(:item, name: "Active Item", price: 999, active: true, category: cat)
      create(:item, name: "Inactive Item", price: 799, active: false, category: cat)
    end

    it ".active returns only active items" do
      expect(described_class.active.pluck(:name)).to eq(["Active Item"])
    end

    it ".for_business_type filters by business type key" do
      bt2 = create(:business_type, :salon_spa)
      cat2 = create(:category, :haircuts, business_type: bt2)
      create(:item, name: "Haircut", price: 3500, category: cat2)

      restaurant_items = described_class.for_business_type("restaurant")
      expect(restaurant_items.count).to eq(2)
    end

    it ".in_category filters by category name" do
      cat2 = create(:category, name: "Desserts", business_type: bt)
      create(:item, name: "Cake", price: 800, category: cat2)

      appetizer_items = described_class.in_category("Appetizers")
      expect(appetizer_items.count).to eq(2)
    end
  end

  describe "#price_dollars" do
    it "converts cents to dollars" do
      item = build(:item, price: 1299)
      expect(item.price_dollars).to eq(12.99)
    end

    it "handles nil price" do
      item = build(:item, price: nil)
      expect(item.price_dollars).to eq(0.0)
    end
  end

  describe "factory traits" do
    it "creates a buffalo wings item with correct attributes" do
      item = create(:item, :buffalo_wings)
      expect(item.name).to eq("Buffalo Wings")
      expect(item.price).to eq(1299)
      expect(item.sku).to eq("REST-APP-001")
    end

    it "defaults active to true" do
      item = create(:item)
      expect(item.active).to be true
    end
  end
end
