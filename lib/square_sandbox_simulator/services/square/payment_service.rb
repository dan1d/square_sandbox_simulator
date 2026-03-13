# frozen_string_literal: true

module SquareSandboxSimulator
  module Services
    module Square
      # Manages Square payments and refunds
      class PaymentService < BaseService
        # Create a payment
        # @param order_id [String] The order ID
        # @param amount [Integer] Amount in cents
        # @param source_id [String] Payment source (default: sandbox card nonce)
        # @param tip_amount [Integer] Tip amount in cents
        # @return [Hash, nil] Payment response
        def create_payment(order_id:, amount:, source_id: "cnon:card-nonce-ok", tip_amount: 0)
          logger.info "Creating payment for order #{order_id}: $#{amount / 100.0}"

          payload = {
            "source_id" => source_id,
            "amount_money" => {
              "amount" => amount,
              "currency" => "USD",
            },
            "order_id" => order_id,
            "location_id" => config.location_id,
          }

          if tip_amount.positive?
            payload["tip_money"] = {
              "amount" => tip_amount,
              "currency" => "USD",
            }
          end

          response = request(:post, "payments",
                             payload: payload,
                             resource_type: "Payment")

          payment = response&.dig("payment")
          logger.info "Payment created: #{payment["id"]} (status: #{payment["status"]})" if payment

          payment
        end

        # Create a cash payment using external payment source
        # @param order_id [String] The order ID
        # @param amount [Integer] Amount in cents
        # @return [Hash, nil] Payment response
        def create_cash_payment(order_id:, amount:)
          logger.info "Creating cash payment for order #{order_id}: $#{amount / 100.0}"

          payload = {
            "source_id" => "EXTERNAL",
            "external_details" => {
              "type" => "CASH",
              "source" => "Cash Register",
            },
            "amount_money" => {
              "amount" => amount,
              "currency" => "USD",
            },
            "order_id" => order_id,
            "location_id" => config.location_id,
          }

          response = request(:post, "payments",
                             payload: payload,
                             resource_type: "Payment")

          payment = response&.dig("payment")
          logger.info "Cash payment created: #{payment["id"]}" if payment

          payment
        end

        # Get a single payment
        # @param payment_id [String] The payment ID
        # @return [Hash, nil] Payment response
        def get_payment(payment_id)
          logger.info "Fetching payment: #{payment_id}"
          response = request(:get, "payments/#{payment_id}",
                             resource_type: "Payment",
                             resource_id: payment_id)
          response&.dig("payment")
        end

        # List payments
        # @return [Array<Hash>] Array of payments
        def list_payments
          logger.info "Listing payments..."
          response = request(:get, "payments")
          payments = response&.dig("payments") || []
          logger.info "Found #{payments.size} payments"
          payments
        end

        # Refund a payment
        # @param payment_id [String] The payment ID to refund
        # @param amount [Integer] Amount to refund in cents
        # @param reason [String] Reason for refund
        # @return [Hash, nil] Refund response
        def refund_payment(payment_id:, amount:, reason:)
          logger.info "Refunding payment #{payment_id}: $#{amount / 100.0} (#{reason})"

          payload = {
            "payment_id" => payment_id,
            "amount_money" => {
              "amount" => amount,
              "currency" => "USD",
            },
            "reason" => reason,
          }

          response = request(:post, "refunds",
                             payload: payload,
                             resource_type: "Refund")

          refund = response&.dig("refund")
          logger.info "Refund created: #{refund["id"]} (status: #{refund["status"]})" if refund

          refund
        end

        # Get a single refund
        # @param refund_id [String] The refund ID
        # @return [Hash, nil] Refund response
        def get_refund(refund_id)
          logger.info "Fetching refund: #{refund_id}"
          response = request(:get, "refunds/#{refund_id}",
                             resource_type: "Refund",
                             resource_id: refund_id)
          response&.dig("refund")
        end
      end
    end
  end
end
