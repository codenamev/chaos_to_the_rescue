# frozen_string_literal: true

require_relative "chaos_to_the_rescue/version"
require_relative "chaos_to_the_rescue/configuration"
require_relative "chaos_to_the_rescue/redactor"
require_relative "chaos_to_the_rescue/logger"
require_relative "chaos_to_the_rescue/llm_client"
require_relative "chaos_to_the_rescue/verifier"
require_relative "chaos_to_the_rescue/chaos_rescue"

# Load Rails integration if Rails is available
if defined?(Rails)
  require_relative "chaos_to_the_rescue/railtie"
end

module ChaosToTheRescue
  class Error < StandardError; end

  class << self
    # Get the global configuration instance
    # @return [Configuration]
    def configuration
      @configuration ||= Configuration.new
    end

    # Configure the gem with a block
    # @yield [Configuration] the configuration object
    def configure
      configuration.configure do |config|
        yield config
      end
    end

    # Reset configuration to defaults
    def reset_configuration!
      @configuration = Configuration.new
    end

    # Get the global logger instance
    # @return [Logger]
    def logger
      @logger ||= ChaosToTheRescue::Logger.instance
    end

    # Verify a method call using a block
    # @param auto_apply [Boolean] whether to automatically apply fixes
    # @yield the method call to verify
    # @return [Verifier::VerificationResult]
    # @example
    #   result = ChaosToTheRescue.verify { Calculator.new.pow(-5, 2) }
    #   puts result.diagnosis if result.failed?
    def verify(auto_apply: false, &block)
      verifier = Verifier.new
      verifier.verify_block(auto_apply: auto_apply, &block)
    end
  end
end
