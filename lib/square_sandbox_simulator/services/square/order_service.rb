# frozen_string_literal: true

module SquareSandboxSimulator
  module Services
    module Square
      # Manages Square orders
      class OrderService < BaseService
        # Create an order
        # @param line_items [Array<Hash>] Array of line item hashes
        # @param discounts [Array<Hash>] Array of discount hashes
        # @param taxes [Array<Hash>] Array of tax hashes
        # @param customer_id [String, nil] Customer ID to associate
        # @return [Hash, nil] Order response
        def create_order(line_items:, discounts: [], taxes: [], customer_id: nil)
          logger.info "Creating order with #{line_items.size} line items..."

          order_data = {
            "location_id" => config.location_id,
            "line_items" => line_items,
          }

          order_data["discounts"] = discounts if discounts.any?
          order_data["taxes"] = taxes if taxes.any?
          order_data["customer_id"] = customer_id if customer_id

          payload = { "order" => order_data }

          response = request(:post, "orders",
                             payload: payload,
                             resource_type: "Order")

          order = response&.dig("order")
          logger.info "Order created: #{order["id"]}" if order
          order
        end

        # Get a single order (Square uses batch-retrieve for single orders)
        # @param order_id [String] The order ID
        # @return [Hash, nil] Order response
        def get_order(order_id)
          logger.info "Fetching order: #{order_id}"

          payload = {
            "order_ids" => [order_id],
          }

          response = request(:post, "orders/batch-retrieve",
                             payload: payload,
                             resource_type: "Order",
                             resource_id: order_id)

          orders = response&.dig("orders") || []
          orders.first
        end

        # Search orders with filters
        # @param filters [Hash] Search filters
        # @return [Array<Hash>] Matching orders
        def search_orders(filters: {})
          logger.info "Searching orders..."

          payload = {
            "location_ids" => [config.location_id],
          }
          payload["query"] = { "filter" => filters } if filters.any?

          response = request(:post, "orders/search",
                             payload: payload,
                             resource_type: "Order")

          orders = response&.dig("orders") || []
          logger.info "Found #{orders.size} orders"
          orders
        end

        # Update an order
        # @param order_id [String] The order ID
        # @param fields [Hash] Fields to update on the order object
        # @param version [Integer] Current order version for optimistic concurrency
        # @return [Hash, nil] Updated order
        def update_order(order_id, fields:, version:)
          logger.info "Updating order: #{order_id}"

          order_data = fields.merge(
            "location_id" => config.location_id,
            "version" => version,
          )

          payload = { "order" => order_data }

          response = request(:put, "orders/#{order_id}",
                             payload: payload,
                             resource_type: "Order",
                             resource_id: order_id)

          response&.dig("order")
        end

        # Calculate order totals without creating
        # @param line_items [Array<Hash>] Array of line item hashes
        # @return [Hash, nil] Calculated order
        def calculate_order(line_items:)
          logger.info "Calculating order..."

          payload = {
            "order" => {
              "location_id" => config.location_id,
              "line_items" => line_items,
            },
          }

          response = request(:post, "orders/calculate",
                             payload: payload,
                             resource_type: "Order")

          response&.dig("order")
        end
      end
    end
  end
end
