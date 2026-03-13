# frozen_string_literal: true

require "faker"

module SquareSandboxSimulator
  module Services
    module Square
      # Manages Square customers
      class CustomerService < BaseService
        # Create a customer
        # @param given_name [String] First name
        # @param family_name [String] Last name
        # @param email [String, nil] Email address
        # @param phone [String, nil] Phone number
        # @return [Hash, nil] Customer response
        def create_customer(given_name:, family_name:, email: nil, phone: nil)
          logger.info "Creating customer: #{given_name} #{family_name}"

          payload = {
            "given_name" => given_name,
            "family_name" => family_name,
          }
          payload["email_address"] = email if email
          payload["phone_number"] = phone if phone

          response = request(:post, "customers",
                             payload: payload,
                             resource_type: "Customer")

          customer = response&.dig("customer")
          logger.info "Customer created: #{customer["id"]}" if customer
          customer
        end

        # List all customers
        # @return [Array<Hash>] Array of customers
        def list_customers
          logger.info "Listing customers..."
          response = request(:get, "customers")
          customers = response&.dig("customers") || []
          logger.info "Found #{customers.size} customers"
          customers
        end

        # Get a single customer
        # @param customer_id [String] The customer ID
        # @return [Hash, nil] Customer response
        def get_customer(customer_id)
          logger.info "Fetching customer: #{customer_id}"
          response = request(:get, "customers/#{customer_id}",
                             resource_type: "Customer",
                             resource_id: customer_id)
          response&.dig("customer")
        end

        # Default customer data for deterministic setup
        DEFAULT_CUSTOMERS = [
          { given: "John", family: "Smith", phone: "+15551000001" },
          { given: "Jane", family: "Doe", phone: "+15551000002" },
          { given: "Bob", family: "Johnson", phone: "+15551000003" },
          { given: "Alice", family: "Williams", phone: "+15551000004" },
          { given: "Charlie", family: "Brown", phone: "+15551000005" },
          { given: "Diana", family: "Davis", phone: "+15551000006" },
          { given: "Eve", family: "Miller", phone: "+15551000007" },
          { given: "Frank", family: "Wilson", phone: "+15551000008" },
          { given: "Grace", family: "Moore", phone: "+15551000009" },
          { given: "Henry", family: "Taylor", phone: "+15551000010" },
          { given: "Ivy", family: "Anderson", phone: "+15551000011" },
          { given: "Jack", family: "Thomas", phone: "+15551000012" },
          { given: "Karen", family: "Jackson", phone: "+15551000013" },
          { given: "Leo", family: "White", phone: "+15551000014" },
          { given: "Maria", family: "Harris", phone: "+15551000015" },
          { given: "Nate", family: "Martin", phone: "+15551000016" },
          { given: "Olivia", family: "Garcia", phone: "+15551000017" },
          { given: "Paul", family: "Martinez", phone: "+15551000018" },
          { given: "Quinn", family: "Robinson", phone: "+15551000019" },
          { given: "Rachel", family: "Clark", phone: "+15551000020" },
        ].freeze

        # Create sample customers if needed (idempotent)
        # @param count [Integer] Minimum number of customers to ensure exist
        # @return [Array<Hash>] All customers
        def ensure_customers(count: 20)
          existing = list_customers
          return existing if existing.size >= count

          needed = count - existing.size
          logger.info "Creating #{needed} sample customers..."

          new_customers = []
          needed.times do |i|
            idx = existing.size + i
            if idx < DEFAULT_CUSTOMERS.size
              cust_data = DEFAULT_CUSTOMERS[idx]
              given = cust_data[:given]
              family = cust_data[:family]
              phone = cust_data[:phone]
            else
              given = Faker::Name.first_name
              family = Faker::Name.last_name
              phone = Faker::PhoneNumber.cell_phone
            end

            safe_given = given.downcase.gsub(/[^a-z0-9]/, "")
            safe_family = family.downcase.gsub(/[^a-z0-9]/, "")

            customer = create_customer(
              given_name: given,
              family_name: family,
              email: "#{safe_given}.#{safe_family}@example.com",
              phone: phone,
            )
            new_customers << customer if customer
          end

          existing + new_customers
        end

        # Delete a customer
        # @param customer_id [String] The customer ID
        def delete_customer(customer_id)
          logger.info "Deleting customer: #{customer_id}"
          request(:delete, "customers/#{customer_id}",
                  resource_type: "Customer",
                  resource_id: customer_id)
        end
      end
    end
  end
end
