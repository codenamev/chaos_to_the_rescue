# frozen_string_literal: true

require "monitor"

module ChaosToTheRescue
  # Thread-safe configuration for ChaosToTheRescue gem
  class Configuration
    include MonitorMixin

    # @return [Boolean] Whether the gem is enabled globally (default: false)
    attr_accessor :enabled

    # @return [Boolean] Whether to automatically define generated methods (default: false)
    attr_accessor :auto_define_methods

    # @return [Array<Regexp>] Patterns for allowed method names
    attr_accessor :allowed_method_name_patterns

    # @return [Array<String, Symbol>] Explicit allowlist of method names
    attr_accessor :allowlist

    # @return [String] LLM model to use (default: "gpt-4o-mini")
    attr_accessor :model

    # @return [Integer] Maximum characters to send in prompts (default: 8000)
    attr_accessor :max_prompt_chars

    # @return [Symbol] Log level (:debug, :info, :warn, :error, :fatal, :unknown)
    attr_accessor :log_level

    # @return [Array<Regexp>] Patterns to redact from prompts
    attr_accessor :redact_patterns

    # @return [Boolean] Whether to log suggestions to file (default: true)
    attr_accessor :log_suggestions

    # @return [String] Path for suggestion log file
    attr_accessor :suggestions_log_path

    # @return [String] OpenAI API key (optional, can also use ENV['OPENAI_API_KEY'])
    attr_accessor :openai_api_key

    # @return [String] Anthropic API key (optional, can also use ENV['ANTHROPIC_API_KEY'])
    attr_accessor :anthropic_api_key

    # @return [Hash] Global method guidance for LLM-generated methods
    attr_accessor :method_guidance

    def initialize
      super # Initialize MonitorMixin

      # Safe defaults - disabled by default
      @enabled = false
      @auto_define_methods = false
      @allowed_method_name_patterns = []
      @allowlist = []
      @model = "gpt-5-mini"
      @max_prompt_chars = 8000
      @log_level = :info
      @log_suggestions = true
      @suggestions_log_path = "tmp/chaos_to_the_rescue_suggestions.log"
      @redact_patterns = default_redact_patterns
      @openai_api_key = nil
      @anthropic_api_key = nil
      @method_guidance = {}
    end

    # Thread-safe configuration block
    # @yield [Configuration] the configuration object
    def configure
      synchronize do
        yield self
      end
    end

    # Check if a method name is allowed based on patterns and allowlist
    # @param method_name [String, Symbol] the method name to check
    # @return [Boolean]
    def method_allowed?(method_name)
      method_str = method_name.to_s
      method_sym = method_name.to_sym

      # Check explicit allowlist
      return true if allowlist.include?(method_str) || allowlist.include?(method_sym)

      # Check patterns
      allowed_method_name_patterns.any? { |pattern| pattern.match?(method_str) }
    end

    # Allow all method names by adding a catch-all pattern
    # WARNING: Use with caution - this allows ChaosRescue to intercept any method call
    # @return [void]
    def allow_everything!
      synchronize do
        @allowed_method_name_patterns = [/.*/]
      end
    end

    # Reset configuration to defaults
    def reset!
      synchronize do
        @enabled = false
        @auto_define_methods = false
        @allowed_method_name_patterns = []
        @allowlist = []
        @model = "gpt-5-mini"
        @max_prompt_chars = 8000
        @log_level = :info
        @log_suggestions = true
        @suggestions_log_path = "tmp/chaos_to_the_rescue_suggestions.log"
        @redact_patterns = default_redact_patterns
        @openai_api_key = nil
        @anthropic_api_key = nil
        @method_guidance = {}
      end
    end

    private

    def default_redact_patterns
      [
        # Environment variable references
        /ENV\[['"]([^'"]+)['"]\]/i,
        /ENV\.fetch\(['"]+([^'"]+)['"]+.*?\)/i,

        # AWS credentials
        /AWS_ACCESS_KEY_ID[=:]\s*['"]?([A-Z0-9]{20})['"]?/i,
        /AWS_SECRET_ACCESS_KEY[=:]\s*['"]?([A-Za-z0-9\/+=]{40})['"]?/i,
        /AKIA[0-9A-Z]{16}/,

        # OpenAI tokens
        /sk-[a-zA-Z0-9]{20,}/,
        /OPENAI_API_KEY[=:]\s*['"]?([^'"\s]+)['"]?/i,

        # GitHub tokens
        /ghp_[a-zA-Z0-9]{20,}/,
        /gho_[a-zA-Z0-9]{20,}/,
        /ghu_[a-zA-Z0-9]{20,}/,
        /ghs_[a-zA-Z0-9]{20,}/,
        /ghr_[a-zA-Z0-9]{20,}/,
        /GITHUB_TOKEN[=:]\s*['"]?([^'"\s]+)['"]?/i,

        # Rails credentials
        /Rails\.application\.credentials\.[a-z_]+/i,

        # Generic secrets
        /API_KEY[=:]\s*['"]?([^'"\s]+)['"]?/i,
        /SECRET[=:]\s*['"]?([^'"\s]+)['"]?/i,
        /TOKEN[=:]\s*['"]?([^'"\s]+)['"]?/i,
        /PASSWORD[=:]\s*['"]?([^'"\s]+)['"]?/i,

        # Private keys
        /-----BEGIN\s+(?:RSA\s+)?PRIVATE\s+KEY-----[\s\S]*?-----END\s+(?:RSA\s+)?PRIVATE\s+KEY-----/i
      ]
    end
  end
end
