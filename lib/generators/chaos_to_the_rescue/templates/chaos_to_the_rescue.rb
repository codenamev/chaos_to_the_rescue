# frozen_string_literal: true

# ChaosToTheRescue Configuration
#
# This gem provides LLM-powered method generation and Rails exception rescue suggestions.
# It is DISABLED by default for safety. Enable only in development/test environments.
#
# Documentation: https://github.com/codenamev/chaos_to_the_rescue

ChaosToTheRescue.configure do |config|
  # === CORE SETTINGS ===

  # Enable/disable the gem globally (default: false)
  # IMPORTANT: Only enable in development/test environments!
  config.enabled = Rails.env.development? || Rails.env.test?

  # Automatically define generated methods on classes (default: false)
  # When false, generated code is only returned as a string
  # When true, methods are dynamically defined (use with caution!)
  # config.auto_define_methods = false

  # === METHOD GENERATION ALLOWLIST ===

  # Regex patterns for allowed method names
  # Only methods matching these patterns will be generated
  # Example: Allow methods starting with "calc_"
  # config.allowed_method_name_patterns = [/^calc_/, /^compute_/]
  config.allowed_method_name_patterns = []

  # Explicit allowlist of method names (as strings or symbols)
  # Example: Allow specific method names
  # config.allowlist = [:my_dynamic_method, "another_method"]
  config.allowlist = []

  # === LLM SETTINGS ===

  # LLM model to use (default: "gpt-4o-mini")
  # Requires ruby_llm gem: gem "ruby_llm", "~> 0.1"
  # config.model = "gpt-4o-mini"

  # Maximum characters to send in prompts (default: 8000)
  # Prevents accidentally sending huge prompts to LLM
  # config.max_prompt_chars = 8000

  # === LOGGING SETTINGS ===

  # Log level (:debug, :info, :warn, :error, :fatal)
  # config.log_level = :info

  # Enable logging suggestions to file (default: true)
  # config.log_suggestions = true

  # Path for suggestion log file (default: "tmp/chaos_to_the_rescue_suggestions.log")
  # config.suggestions_log_path = "tmp/chaos_to_the_rescue_suggestions.log"

  # === SECURITY SETTINGS ===

  # Additional regex patterns to redact from prompts
  # Default patterns already cover: ENV vars, AWS keys, OpenAI tokens,
  # GitHub tokens, Rails credentials, and generic API_KEY/SECRET/TOKEN patterns
  #
  # Add custom patterns if you have other sensitive data:
  # config.redact_patterns << /CUSTOM_SECRET[=:]\s*['"]?([^'"\s]+)['"]?/i
end

# === USAGE EXAMPLES ===

# 1. Method Generation with ChaosRescue module:
#
#   class Calculator
#     include ChaosToTheRescue::ChaosRescue
#     chaos_rescue_enabled! # Enable for this class
#   end
#
#   calc = Calculator.new
#   calc.calc_fibonacci(10) # Method generated on-the-fly if allowlisted
#

# 2. Rails rescue_from integration:
#
#   class ApplicationController < ActionController::Base
#     include ChaosToTheRescue::RescueFrom
#
#     rescue_from StandardError do |exception|
#       suggestion = chaos_suggest_fix(
#         exception,
#         guidance: "This is a payment processing error"
#       )
#
#       # Use suggestion to fix the issue or log it
#       Rails.logger.info("Suggestion: #{suggestion[:title]}")
#       Rails.logger.info("Diagnosis: #{suggestion[:diagnosis]}")
#
#       # Render error page
#       render "errors/500", status: :internal_server_error
#     end
#   end
