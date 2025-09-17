module PaymentCore
  module Models
    module Decorators
      module PaymentMethod
        module Provisioned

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

            def provisioned(**opts, &block)
              include PaymentCore::Models::Decorators::PaymentMethod.intent_driven
            end

          end

        end
      end
    end
  end
end
