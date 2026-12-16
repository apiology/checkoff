# frozen_string_literal: true

module Checkoff
  module Internal
    # Asserts a value is not nil, for values the code knows are present
    module Must
      # @generic T
      # @param value [generic<T>, nil]
      # @return [generic<T>]
      def self.must(value)
        case value
        when nil then raise TypeError, 'Passed nil into must'
        else value
        end
      end
    end
  end
end
