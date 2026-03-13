# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Services::Square::CatalogService do
  before { stub_square_credentials }

  let(:service) { described_class.new }
  let(:base_url) { "https://connect.squareupsandbox.com/v2" }

  describe "#upsert_category" do
    it "creates a category via POST /v2/catalog/object" do
      stub_request(:post, "#{base_url}/catalog/object")
        .with do |req|
          body = JSON.parse(req.body)
          body["object"]["type"] == "CATEGORY" &&
            body["object"]["category_data"]["name"] == "Beverages"
        end
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "CATEGORY",
              id: "CAT_BEV_001",
              category_data: { name: "Beverages" },
              version: 1,
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.upsert_category(name: "Beverages")

      expect(result).to be_a(Hash)
      expect(result.dig("catalog_object", "id")).to eq("CAT_BEV_001")
      expect(result.dig("catalog_object", "type")).to eq("CATEGORY")
    end

    it "includes idempotency_key in the request" do
      stub_request(:post, "#{base_url}/catalog/object")
        .to_return(
          status: 200,
          body: { catalog_object: { id: "CAT_001", type: "CATEGORY" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.upsert_category(name: "Food")

      expect(WebMock).to(have_requested(:post, "#{base_url}/catalog/object")
        .with { |req| JSON.parse(req.body).key?("idempotency_key") })
    end
  end

  describe "#upsert_item" do
    it "creates an item with a variation" do
      stub_request(:post, "#{base_url}/catalog/object")
        .with do |req|
          body = JSON.parse(req.body)
          obj = body["object"]
          obj["type"] == "ITEM" &&
            obj["item_data"]["name"] == "Latte" &&
            obj["item_data"]["variations"].first["item_variation_data"]["price_money"]["amount"] == 450
        end
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "ITEM",
              id: "ITEM_LATTE_001",
              item_data: {
                name: "Latte",
                variations: [
                  {
                    type: "ITEM_VARIATION",
                    id: "VAR_LATTE_001",
                    item_variation_data: {
                      name: "Regular",
                      pricing_type: "FIXED_PRICING",
                      price_money: { amount: 450, currency: "USD" },
                    },
                  },
                ],
              },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.upsert_item(name: "Latte", price_cents: 450)

      expect(result.dig("catalog_object", "id")).to eq("ITEM_LATTE_001")
      variation = result.dig("catalog_object", "item_data", "variations")&.first
      expect(variation.dig("item_variation_data", "price_money", "amount")).to eq(450)
    end

    it "includes category_id when provided" do
      stub_request(:post, "#{base_url}/catalog/object")
        .with do |req|
          body = JSON.parse(req.body)
          body["object"]["item_data"]["category_id"] == "CAT_BEV_001"
        end
        .to_return(
          status: 200,
          body: { catalog_object: { id: "ITEM_002", type: "ITEM" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.upsert_item(name: "Espresso", price_cents: 350, category_id: "CAT_BEV_001")

      expect(result).to be_a(Hash)
    end

    it "sets variation name to Regular" do
      stub_request(:post, "#{base_url}/catalog/object")
        .with do |req|
          body = JSON.parse(req.body)
          body["object"]["item_data"]["variations"].first["item_variation_data"]["name"] == "Regular"
        end
        .to_return(
          status: 200,
          body: { catalog_object: { id: "ITEM_003", type: "ITEM" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.upsert_item(name: "Mocha", price_cents: 500)

      expect(WebMock).to have_requested(:post, "#{base_url}/catalog/object").once
    end
  end

  describe "#upsert_discount" do
    it "creates a percentage discount" do
      stub_request(:post, "#{base_url}/catalog/object")
        .with do |req|
          body = JSON.parse(req.body)
          obj = body["object"]
          obj["type"] == "DISCOUNT" &&
            obj["discount_data"]["discount_type"] == "FIXED_PERCENTAGE" &&
            obj["discount_data"]["percentage"] == "10.0"
        end
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "DISCOUNT",
              id: "DISC_001",
              discount_data: {
                name: "10% Off",
                discount_type: "FIXED_PERCENTAGE",
                percentage: "10.0",
              },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.upsert_discount(name: "10% Off", percentage: "10.0")

      expect(result.dig("catalog_object", "id")).to eq("DISC_001")
    end

    it "creates a fixed amount discount" do
      stub_request(:post, "#{base_url}/catalog/object")
        .with do |req|
          body = JSON.parse(req.body)
          body["object"]["discount_data"]["discount_type"] == "FIXED_AMOUNT" &&
            body["object"]["discount_data"]["amount_money"]["amount"] == 500
        end
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "DISCOUNT",
              id: "DISC_002",
              discount_data: { name: "$5 Off", discount_type: "FIXED_AMOUNT" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.upsert_discount(name: "$5 Off", amount_cents: 500)

      expect(result.dig("catalog_object", "id")).to eq("DISC_002")
    end

    it "raises ArgumentError when neither percentage nor amount_cents provided" do
      expect do
        service.upsert_discount(name: "Bad Discount")
      end.to raise_error(ArgumentError, /Must provide either percentage or amount_cents/)
    end
  end

  describe "#upsert_tax" do
    it "creates a tax with percentage" do
      stub_request(:post, "#{base_url}/catalog/object")
        .with do |req|
          body = JSON.parse(req.body)
          body["object"]["type"] == "TAX" &&
            body["object"]["tax_data"]["percentage"] == "8.25"
        end
        .to_return(
          status: 200,
          body: {
            catalog_object: {
              type: "TAX",
              id: "TAX_001",
              tax_data: { name: "Sales Tax", percentage: "8.25", calculation_phase: "TAX_SUBTOTAL_PHASE" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.upsert_tax(name: "Sales Tax", percentage: "8.25")

      expect(result.dig("catalog_object", "id")).to eq("TAX_001")
    end
  end

  describe "#list_catalog" do
    it "lists all catalog objects" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "ITEM", id: "ITEM_001" },
              { type: "CATEGORY", id: "CAT_001" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      objects = service.list_catalog

      expect(objects).to be_an(Array)
      expect(objects.size).to eq(2)
    end

    it "filters by types when provided" do
      stub_request(:get, "#{base_url}/catalog/list")
        .with(query: { types: "ITEM" })
        .to_return(
          status: 200,
          body: { objects: [{ type: "ITEM", id: "ITEM_001" }] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      objects = service.list_catalog(types: "ITEM")

      expect(objects.size).to eq(1)
      expect(objects.first["type"]).to eq("ITEM")
    end

    it "returns empty array when no objects exist" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      objects = service.list_catalog

      expect(objects).to eq([])
    end
  end

  describe "#get_object" do
    it "fetches a single catalog object" do
      stub_request(:get, "#{base_url}/catalog/object/ITEM_001")
        .to_return(
          status: 200,
          body: {
            object: { type: "ITEM", id: "ITEM_001", item_data: { name: "Latte" } },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.get_object("ITEM_001")

      expect(result["id"]).to eq("ITEM_001")
      expect(result.dig("item_data", "name")).to eq("Latte")
    end
  end

  describe "#delete_object" do
    it "deletes a catalog object" do
      stub_request(:delete, "#{base_url}/catalog/object/ITEM_001")
        .to_return(
          status: 200,
          body: { deleted_object_ids: ["ITEM_001"] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.delete_object("ITEM_001")

      expect(result["deleted_object_ids"]).to include("ITEM_001")
    end
  end

  describe "#batch_upsert" do
    it "batch upserts multiple objects" do
      objects = [
        { "type" => "ITEM", "id" => "#item1", "item_data" => { "name" => "Item 1" } },
        { "type" => "ITEM", "id" => "#item2", "item_data" => { "name" => "Item 2" } },
      ]

      stub_request(:post, "#{base_url}/catalog/batch-upsert")
        .with do |req|
          body = JSON.parse(req.body)
          body["batches"].first["objects"].size == 2
        end
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "ITEM", id: "ITEM_A", item_data: { name: "Item 1" } },
              { type: "ITEM", id: "ITEM_B", item_data: { name: "Item 2" } },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.batch_upsert(objects: objects)

      expect(result["objects"].size).to eq(2)
    end
  end

  describe "#list_catalog without types" do
    it "does not include types param when types is nil" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: { objects: [{ type: "ITEM", id: "ITEM_001" }] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      objects = service.list_catalog

      expect(objects.size).to eq(1)
      expect(WebMock).to(have_requested(:get, "#{base_url}/catalog/list")
        .with { |req| URI.parse(req.uri).query.nil? })
    end
  end

  describe "#get_object with nil response" do
    it "returns nil when response has no object key" do
      stub_request(:get, "#{base_url}/catalog/object/OBJ_MISSING")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.get_object("OBJ_MISSING")

      expect(result).to be_nil
    end

    it "returns nil when response is nil (empty body)" do
      stub_request(:get, "#{base_url}/catalog/object/OBJ_NIL")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      result = service.get_object("OBJ_NIL")

      expect(result).to be_nil
    end
  end

  describe "#list_catalog with nil response (empty body)" do
    it "returns empty array when response is nil" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      objects = service.list_catalog

      expect(objects).to eq([])
    end
  end

  describe "#delete_all" do
    it "lists and deletes all catalog objects" do
      stub_request(:get, "#{base_url}/catalog/list")
        .to_return(
          status: 200,
          body: {
            objects: [
              { type: "ITEM", id: "ITEM_001" },
              { type: "CATEGORY", id: "CAT_001" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:delete, "#{base_url}/catalog/object/ITEM_001")
        .to_return(
          status: 200,
          body: { deleted_object_ids: ["ITEM_001"] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:delete, "#{base_url}/catalog/object/CAT_001")
        .to_return(
          status: 200,
          body: { deleted_object_ids: ["CAT_001"] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.delete_all

      expect(WebMock).to have_requested(:delete, "#{base_url}/catalog/object/ITEM_001")
      expect(WebMock).to have_requested(:delete, "#{base_url}/catalog/object/CAT_001")
    end
  end
end
