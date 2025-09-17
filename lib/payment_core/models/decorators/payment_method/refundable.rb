module PaymentCore
  module Models
    module Decorators
      module PaymentMethod
        module Refundable

          extend ::PaymentCore::Models::Decorators::PaymentMethod::Object

          def self.included base
            raise "Invalid : #{base.name} does not include #{PaymentCore::Models::Decorators::PaymentMethod.object} module" unless base.include?(PaymentCore::Models::Decorators::PaymentMethod.object)
            base.extend ClassMethods
          end

          def self.default_options
            {
              #....
            }
          end

          module ClassMethods

            def refundable(**opts, &block)
              allows_entry_type('refund')
            end

          end

        end
      end
    end
  end
end
