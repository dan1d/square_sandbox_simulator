# frozen_string_literal: true

module SquareSandboxSimulator
  module Services
    module Square
      # Manages Square Catalog: categories, items, discounts, taxes
      class CatalogService < BaseService
        # Upsert a category
        # @param name [String] Category name
        # @return [Hash] Catalog object response
        def upsert_category(name:)
          logger.info "Upserting category: #{name}"

          payload = {
            "object" => {
              "type" => "CATEGORY",
              "id" => "##{name.downcase.gsub(/\s+/, "_")}",
              "category_data" => {
                "name" => name,
              },
            },
          }

          request(:post, "catalog/object",
                  payload: payload,
                  resource_type: "CatalogObject")
        end

        # Upsert an item with a variation
        # @param name [String] Item name
        # @param price_cents [Integer] Price in cents
        # @param category_id [String, nil] Category ID to associate
        # @return [Hash] Catalog object response
        def upsert_item(name:, price_cents:, category_id: nil)
          logger.info "Upserting item: #{name} ($#{price_cents / 100.0})"

          item_id = "##{name.downcase.gsub(/\s+/, "_")}"
          variation_id = "#{item_id}_variation"

          item_data = {
            "name" => name,
            "variations" => [
              {
                "type" => "ITEM_VARIATION",
                "id" => variation_id,
                "item_variation_data" => {
                  "name" => "Regular",
                  "pricing_type" => "FIXED_PRICING",
                  "price_money" => {
                    "amount" => price_cents,
                    "currency" => "USD",
                  },
                },
              },
            ],
          }

          item_data["category_id"] = category_id if category_id

          payload = {
            "object" => {
              "type" => "ITEM",
              "id" => item_id,
              "item_data" => item_data,
            },
          }

          request(:post, "catalog/object",
                  payload: payload,
                  resource_type: "CatalogObject")
        end

        # Upsert a discount
        # @param name [String] Discount name
        # @param percentage [String, nil] Percentage (e.g. "10.0")
        # @param amount_cents [Integer, nil] Fixed amount in cents
        # @return [Hash] Catalog object response
        def upsert_discount(name:, percentage: nil, amount_cents: nil)
          logger.info "Upserting discount: #{name}"

          discount_data = { "name" => name }

          if percentage
            discount_data["discount_type"] = "FIXED_PERCENTAGE"
            discount_data["percentage"] = percentage.to_s
          elsif amount_cents
            discount_data["discount_type"] = "FIXED_AMOUNT"
            discount_data["amount_money"] = {
              "amount" => amount_cents,
              "currency" => "USD",
            }
          else
            raise ArgumentError, "Must provide either percentage or amount_cents"
          end

          payload = {
            "object" => {
              "type" => "DISCOUNT",
              "id" => "#discount_#{name.downcase.gsub(/\s+/, "_")}",
              "discount_data" => discount_data,
            },
          }

          request(:post, "catalog/object",
                  payload: payload,
                  resource_type: "CatalogObject")
        end

        # Upsert a tax
        # @param name [String] Tax name
        # @param percentage [String] Tax percentage (e.g. "8.25")
        # @return [Hash] Catalog object response
        def upsert_tax(name:, percentage:)
          logger.info "Upserting tax: #{name} (#{percentage}%)"

          payload = {
            "object" => {
              "type" => "TAX",
              "id" => "#tax_#{name.downcase.gsub(/\s+/, "_")}",
              "tax_data" => {
                "name" => name,
                "calculation_phase" => "TAX_SUBTOTAL_PHASE",
                "inclusion_type" => "ADDITIVE",
                "percentage" => percentage.to_s,
              },
            },
          }

          request(:post, "catalog/object",
                  payload: payload,
                  resource_type: "CatalogObject")
        end

        # List catalog objects
        # @param types [String, nil] Comma-separated types (e.g. "ITEM,CATEGORY")
        # @return [Array<Hash>] Array of catalog objects
        def list_catalog(types: nil)
          logger.info "Listing catalog#{" (types: #{types})" if types}..."

          params = {}
          params[:types] = types if types

          response = request(:get, "catalog/list", params: params)
          objects = response&.dig("objects") || []
          logger.info "Found #{objects.size} catalog objects"
          objects
        end

        # Get a single catalog object
        # @param object_id [String] Catalog object ID
        # @return [Hash, nil] Catalog object
        def get_object(object_id)
          logger.info "Fetching catalog object: #{object_id}"
          response = request(:get, "catalog/object/#{object_id}")
          response&.dig("object")
        end

        # Delete a catalog object
        # @param object_id [String] Catalog object ID
        # @return [Hash, nil] Deleted object IDs
        def delete_object(object_id)
          logger.info "Deleting catalog object: #{object_id}"
          request(:delete, "catalog/object/#{object_id}",
                  resource_type: "CatalogObject",
                  resource_id: object_id)
        end

        # Batch upsert catalog objects
        # @param objects [Array<Hash>] Array of catalog object batches
        # @return [Hash] Batch upsert response
        def batch_upsert(objects:)
          logger.info "Batch upserting #{objects.size} objects..."

          payload = {
            "batches" => [
              {
                "objects" => objects,
              },
            ],
          }

          request(:post, "catalog/batch-upsert",
                  payload: payload,
                  resource_type: "CatalogObject")
        end

        # Delete all catalog objects
        def delete_all
          logger.warn "Deleting all catalog objects..."

          all_objects = list_catalog
          all_objects.each do |obj|
            with_api_fallback(fallback: nil) do
              delete_object(obj["id"])
            end
          end

          logger.info "All catalog objects deleted"
        end
      end
    end
  end
end
