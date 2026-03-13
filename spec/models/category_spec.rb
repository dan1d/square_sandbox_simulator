# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Models::Category, :db do
  describe "validations" do
    it "requires name" do
      cat = build(:category, name: nil)
      expect(cat).not_to be_valid
      expect(cat.errors[:name]).to include("can't be blank")
    end

    it "allows duplicate names (mirrors real Square merchants)" do
      bt = create(:business_type, :cafe_bakery)
      create(:category, name: "Coffee & Espresso", business_type: bt)
      dup = build(:category, name: "Coffee & Espresso", business_type: bt)
      expect(dup).to be_valid
    end

    it "creates a valid category with all attributes" do
      cat = create(:category, :appetizers)
      expect(cat).to be_persisted
      expect(cat.name).to eq("Appetizers")
      expect(cat.sort_order).to eq(1)
    end
  end

  describe "associations" do
    it "belongs_to business_type" do
      cat = create(:category, :appetizers)
      expect(cat.business_type).to be_a(SquareSandboxSimulator::Models::BusinessType)
    end

    it "has_many items with cascade delete" do
      cat = create(:category, :appetizers)
      create(:item, :buffalo_wings, category: cat)
      expect(cat.items.count).to eq(1)
      expect { cat.destroy }.to change { SquareSandboxSimulator::Models::Item.count }.by(-1)
    end
  end

  describe "scopes" do
    let!(:bt) { create(:business_type, :restaurant) }

    it ".sorted orders by sort_order" do
      cat_b = create(:category, name: "Desserts", sort_order: 3, business_type: bt)
      cat_a = create(:category, name: "Appetizers", sort_order: 1, business_type: bt)
      cat_c = create(:category, name: "Entrees", sort_order: 2, business_type: bt)

      sorted = described_class.sorted.pluck(:name)
      expect(sorted).to eq(["Appetizers", "Entrees", "Desserts"])
    end

    it ".with_items returns only categories that have items" do
      cat_with = create(:category, name: "Appetizers", business_type: bt)
      _cat_without = create(:category, name: "Empty", business_type: bt)
      create(:item, name: "Wings", price: 999, category: cat_with)

      result = described_class.with_items
      expect(result.pluck(:name)).to eq(["Appetizers"])
    end
  end

  describe "traits" do
    it "creates category with tax_group" do
      cat = create(:category, :appetizers)
      expect(cat.tax_group).to eq("food")
    end

    it "creates cafe category with beverage tax_group" do
      cat = create(:category, :coffee_espresso)
      expect(cat.tax_group).to eq("beverage")
    end

    it "creates salon category with service tax_group" do
      cat = create(:category, :haircuts)
      expect(cat.tax_group).to eq("service")
    end
  end
end
