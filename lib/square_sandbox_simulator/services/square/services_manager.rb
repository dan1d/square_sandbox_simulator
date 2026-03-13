# frozen_string_literal: true

module SquareSandboxSimulator
  module Services
    module Square
      # Central manager for all Square services
      # Provides thread-safe, lazy-loaded access to all service classes
      class ServicesManager
        attr_reader :config

        def initialize(config: nil)
          @config = config || SquareSandboxSimulator.configuration
          @mutex = Mutex.new
        end

        def catalog
          thread_safe_memoize(:@catalog) { CatalogService.new(config: config) }
        end

        def order
          thread_safe_memoize(:@order) { OrderService.new(config: config) }
        end

        def payment
          thread_safe_memoize(:@payment) { PaymentService.new(config: config) }
        end

        def customer
          thread_safe_memoize(:@customer) { CustomerService.new(config: config) }
        end

        def team
          thread_safe_memoize(:@team) { TeamService.new(config: config) }
        end

        # Clear all cached service instances
        def clear_services
          @mutex.synchronize do
            instance_variables.each do |var|
              next if var == :@config || var == :@mutex

              instance_variable_set(var, nil)
            end
          end
        end

        private

        # Thread-safe memoization pattern
        def thread_safe_memoize(ivar_name)
          # Fast path: return if already set
          value = instance_variable_get(ivar_name)
          return value if value

          # Slow path: synchronize and check again
          @mutex.synchronize do
            value = instance_variable_get(ivar_name)
            return value if value

            value = yield
            instance_variable_set(ivar_name, value)
            value
          end
        end
      end
    end
  end
end
