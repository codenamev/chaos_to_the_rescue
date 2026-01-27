# frozen_string_literal: true

module ChaosToTheRescue
  # Redacts sensitive information from strings before sending to LLM
  class Redactor
    REDACTED_PLACEHOLDER = "[REDACTED]"

    # @param patterns [Array<Regexp>] patterns to redact
    def initialize(patterns = nil)
      @patterns = patterns || ChaosToTheRescue.configuration.redact_patterns
    end

    # Redact sensitive information from text
    # @param text [String] the text to redact
    # @return [String] the redacted text
    def redact(text)
      return "" if text.nil? || text.empty?

      redacted = text.dup

      @patterns.each do |pattern|
        redacted.gsub!(pattern, REDACTED_PLACEHOLDER)
      end

      redacted
    end

    # Redact sensitive information from a hash (recursive)
    # @param hash [Hash] the hash to redact
    # @return [Hash] a new hash with redacted values
    def redact_hash(hash)
      return {} unless hash.is_a?(Hash)

      hash.transform_values do |value|
        case value
        when String
          redact(value)
        when Hash
          redact_hash(value)
        when Array
          value.map { |item| item.is_a?(String) ? redact(item) : item }
        else
          value
        end
      end
    end

    # Redact sensitive information from an array
    # @param array [Array] the array to redact
    # @return [Array] a new array with redacted values
    def redact_array(array)
      return [] unless array.is_a?(Array)

      array.map do |item|
        case item
        when String
          redact(item)
        when Hash
          redact_hash(item)
        when Array
          redact_array(item)
        else
          item
        end
      end
    end

    # Redact sensitive information from any object by converting to string
    # @param obj [Object] the object to redact
    # @return [String] the redacted string representation
    def redact_object(obj)
      return "" if obj.nil?
      redact(obj.to_s)
    end
  end
end
