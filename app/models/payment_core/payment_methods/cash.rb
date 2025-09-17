module PaymentCore
  module PaymentMethods
    class Cash < ::PaymentCore::PaymentMethod

      self.method_type= "cash"
      self.method_name = "cash"

    end
  end
end
