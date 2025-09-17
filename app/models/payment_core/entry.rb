module PaymentCore
  class Entry < ::PaymentCore.config.application_record_base_constant

    self.table_name = "payment_core_entries"

    #core setup
    include ::PaymentCore::Models::Decorators::Entry::Object

    acts_as_paranoid if ::PaymentCore.config.soft_delete_enabled

    #relations
    if ::PaymentCore.config.soft_delete_enabled
      belongs_to :payment_intent, -> { with_deleted }, class_name: "PaymentCore::PaymentIntent", foreign_key: 'payment_intent_id', optional: true
      belongs_to :payment_method, -> { with_deleted }, class_name: 'PaymentCore::PaymentMethod', foreign_key: 'payment_method_id', counter_cache: :entries_count, optional: true
      belongs_to :parent, -> { with_deleted }, class_name: 'PaymentCore::Entry', foreign_key: 'parent_id', optional: true
      has_many :components, -> { with_deleted }, class_name: 'PaymentCore::Entry', foreign_key: 'parent_id', dependent: :destroy
    else
      belongs_to :payment_intent, class_name: "PaymentCore::PaymentIntent", foreign_key: 'payment_intent_id', optional: true
      belongs_to :payment_method, class_name: 'PaymentCore::PaymentMethod', foreign_key: 'payment_method_id', counter_cache: :entries_count, optional: true
      belongs_to :parent, class_name: 'PaymentCore::Entry', foreign_key: 'parent_id', optional: true
      has_many :components, class_name: 'PaymentCore::Entry', foreign_key: 'parent_id', dependent: :destroy
    end
    belongs_to :payable, polymorphic: true, optional: true
    belongs_to :payer, polymorphic: true, optional: true
    belongs_to :paid_at, polymorphic: true, optional: true
    belongs_to :reference, polymorphic: true, optional: true

    accepts_nested_attributes_for :components, reject_if: :all_blank

    #scopes
    scope :with_entry_types, -> (*types) {
      types = ::PaymentCore::Entry.entry_types(*types).map(&:name)
      where(type: types)
    }

    scope :with_directions, -> (*args) {
      types = ::PaymentCore::Entry.directions(*args).map(&:name)
      where(type: types)
    }

    grape_api_resource 'payment_core', default: true do
      query_scope do |api|
        api.current_holder.payment_entries
      end
      presenter "PaymentCore::Grape::Presenters::Entry"
    end

    #callbacks
    #
    # with_options if: proc {|record| record.parent && record.parent.wrapper? } do
    #   validate do
    #     sibling_types = parent.components.reject(&:marked_for_destruction?)
    #                                  .reject { |c| c == self }
    #                                  .map{|c| c.class.entry_type }
    #                                  .uniq

    #     if sibling_types.any? && !sibling_types.include?(self.class.entry_type)
    #       errors.add(:type, :invalid)
    #     end
    #   end
    # end

    with_options unless: :wrapper? do
      validates :payment_method, presence: true
      validates :amount, presence: true, numericality: { greater_than_or_equal_to: 0, allow_blank: true }
      validates :currency, presence: true
    end
    with_options if: :payment_method do
      validate do
        entry_type = self.class.entry_type
        unless payment_method.class.allowed_entry_types.include?(entry_type)
          errors.add(:payment_method, :invalid)
        end
      end
      validates :payment_method_amount, presence: true, numericality: { greater_than_or_equal_to: 0, allow_blank: true }
    end
    with_options if: :parent do
      validate do
        errors.add(:parent, :invalid) unless parent.wrapper?
      end
      after_save do
        parent.success! if parent.may_success?
      end
    end
    with_options if: proc {|record| !record.partial && record.payable } do
      validate do
        if amount < payable.payable_unpaid_amount
          errors.add(:amount, :invalid)
        end
      end
    end
    with_options if: :payable do
      validate on: :create do
        if payable.payable_status == "paid"
          errors.add(:amount, "paid")
        end
      end
    end

    # def self.idempotency_key_fields
    #   [
    #     :payable_type,
    #     :payable_id,
    #     :payer_type,
    #     :payer_id,
    #     :payment_method_id,
    #     :amount,
    #     :currency
    #   ]
    # end

    def self.wrap(entries=[], params={}, &block)
      result =
      if block_given?
        wrapper = PaymentCore::Entries::Wrapper.new(params)
        wrapper.pending
        wrapper.idempotency_lock!(window: 5.seconds) do
          begin
            if wrapper.process!
              entries.each_with_index do |entry, i|
                yield(entry, wrapper)
                wrapper.components << entry
                wrapper = entry.parent
                entry.errors.each {|e| wrapper.errors.import e, **e.options.merge(attribute: "components.#{i}.#{e.attribute}")}
              end
            end
            wrapper.success! unless wrapper.succeeded?
            raise ActiveRecord::Rollback if wrapper.errors.any?
          rescue => e
            wrapper.errors.add(:base, e.message) unless wrapper.errors.any?
            raise ActiveRecord::Rollback, e.message
          end
        end
        wrapper
        # if entries.length > 1
        #   wrapper = PaymentCore::Entries::Wrapper.new(params)
        #   wrapper.pending
        #   wrapper.idempotency_lock! do
        #     begin
        #       if wrapper.process!
        #         entries.each_with_index do |entry, i|
        #           yield(entry, wrapper)
        #           wrapper.components << entry
        #           entry.errors.each {|e| wrapper.errors.import e, **e.options.merge(attribute: "components.#{i}.#{e.attribute}")}
        #         end
        #       end
        #       raise ActiveRecord::Rollback if wrapper.errors.any?
        #     rescue
        #       raise ActiveRecord::Rollback
        #     end
        #   end
        #   wrapper
        # else
        #   entry = entries[0]
        #   if entry
        #     entry.idempotency_lock! do
        #       yield(entry)
        #       entry.save unless entry.persisted?
        #     end
        #     entry
        #   end
        # end
      end
      result = if result.nil?
        result = self.class.new
        result.errors.add(:id, :invalid)
        result
      else
        result
      end
    end

  end
end
