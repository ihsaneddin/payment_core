module PaymentCore
  module Models
    module Decorators
      module PaymentMethod
        module Withdrawable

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

            def withdrawable(**opts, &block)
              allows_entry_type('withdraw')
            end

          end

        end
      end
    end
  end
end
