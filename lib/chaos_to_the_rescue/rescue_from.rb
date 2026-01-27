# frozen_string_literal: true

require "fileutils"

module ChaosToTheRescue
  # Controller concern for Rails rescue_from integration
  module RescueFrom
    extend ActiveSupport::Concern

    # Generate a fix suggestion for an exception
    # @param exception [Exception] the exception to analyze
    # @param guidance [String] optional guidance for the LLM
    # @return [Hash] suggestion with :title, :diagnosis, :proposed_changes, :files_to_edit
    def chaos_suggest_fix(exception, guidance: nil)
      unless ChaosToTheRescue.configuration.enabled
        ChaosToTheRescue.logger.warn("chaos_suggest_fix called but ChaosToTheRescue is disabled")
        return {
          title: "ChaosToTheRescue Disabled",
          diagnosis: "ChaosToTheRescue is not enabled. Enable it in your configuration.",
          proposed_changes: "",
          files_to_edit: []
        }
      end

      context = build_exception_context(exception, guidance)

      begin
        suggestion = llm_client.suggest_fix(context)

        # Log the suggestion if configured
        log_suggestion(exception, suggestion) if ChaosToTheRescue.configuration.log_suggestions

        suggestion
      rescue LLMClient::LLMNotAvailableError => e
        ChaosToTheRescue.logger.error("LLM not available: #{e.message}")
        {
          title: "LLM Not Available",
          diagnosis: e.message,
          proposed_changes: "",
          files_to_edit: []
        }
      rescue => e
        ChaosToTheRescue.logger.error("Failed to generate fix suggestion: #{e.message}")
        {
          title: "Error Generating Suggestion",
          diagnosis: "Failed to generate suggestion: #{e.message}",
          proposed_changes: "",
          files_to_edit: []
        }
      end
    end

    private

    # Build context hash for exception analysis
    # @param exception [Exception] the exception
    # @param guidance [String] optional guidance
    # @return [Hash] context for LLM
    def build_exception_context(exception, guidance)
      {
        exception_class: exception.class.name,
        exception_message: sanitize_exception_message(exception.message),
        backtrace: sanitize_backtrace(exception.backtrace),
        guidance: guidance,
        controller_name: controller_name,
        action_name: action_name,
        request_method: request.request_method,
        request_path: request.path,
        params: sanitize_params(params.to_unsafe_h)
      }
    rescue => e
      ChaosToTheRescue.logger.warn("Failed to build full exception context: #{e.message}")
      {
        exception_class: exception.class.name,
        exception_message: exception.message.to_s,
        backtrace: exception.backtrace,
        guidance: guidance
      }
    end

    # Sanitize exception message to remove sensitive data
    # @param message [String] the exception message
    # @return [String] sanitized message
    def sanitize_exception_message(message)
      redactor.redact(message.to_s)
    end

    # Sanitize backtrace to remove sensitive paths
    # @param backtrace [Array<String>] the backtrace
    # @return [Array<String>] sanitized backtrace
    def sanitize_backtrace(backtrace)
      return [] unless backtrace

      backtrace.first(20).map do |line|
        # Replace absolute paths with relative paths for privacy
        line.gsub(Rails.root.to_s, "[RAILS_ROOT]")
      end
    end

    # Sanitize params to remove sensitive data
    # @param params [Hash] the params hash
    # @return [Hash] sanitized params
    def sanitize_params(params)
      # Remove common sensitive keys
      sensitive_keys = %w[password password_confirmation token secret api_key access_token]

      params.except(*sensitive_keys).transform_values do |value|
        if value.is_a?(String)
          redactor.redact(value)
        else
          value
        end
      end
    end

    # Log the suggestion to file
    # @param exception [Exception] the exception
    # @param suggestion [Hash] the suggestion
    def log_suggestion(exception, suggestion)
      log_path = ChaosToTheRescue.configuration.suggestions_log_path

      # Ensure directory exists
      FileUtils.mkdir_p(File.dirname(log_path))

      File.open(log_path, "a") do |f|
        f.puts "=" * 80
        f.puts "Timestamp: #{Time.now.iso8601}"
        f.puts "Exception: #{exception.class.name}: #{exception.message}"
        f.puts "Controller: #{controller_name}##{action_name}"
        f.puts "\nSuggestion:"
        f.puts "Title: #{suggestion[:title]}"
        f.puts "Diagnosis: #{suggestion[:diagnosis]}"
        f.puts "\nProposed Changes:"
        f.puts suggestion[:proposed_changes]
        f.puts "\nFiles to Edit:"
        suggestion[:files_to_edit].each { |file| f.puts "  - #{file}" }
        f.puts "=" * 80
        f.puts
      end
    rescue => e
      ChaosToTheRescue.logger.error("Failed to log suggestion: #{e.message}")
    end

    # Get the LLM client instance
    # @return [LLMClient]
    def llm_client
      @llm_client ||= LLMClient.new
    end

    # Get the redactor instance
    # @return [Redactor]
    def redactor
      @redactor ||= Redactor.new
    end
  end
end
