# frozen_string_literal: true

module ChaosToTheRescue
  # Abstract interface for LLM interactions
  class LLMClient
    class LLMNotAvailableError < StandardError; end
    class LLMRequestError < StandardError; end

    def initialize
      @redactor = Redactor.new
      check_llm_availability!
      configure_ruby_llm!
    end

    # Generate Ruby method code based on context
    # @param context [Hash] context including :method_name, :class_name, :args, etc.
    # @return [Hash] with keys: :method_name, :ruby_code, :explanation
    def generate_method_code(context)
      prompt = build_method_generation_prompt(context)
      redacted_prompt = truncate_prompt(@redactor.redact(prompt))

      ChaosToTheRescue.logger.debug("Generating method code for #{context[:method_name]}")

      response = call_llm(redacted_prompt)
      parse_method_generation_response(response, context[:method_name])
    rescue => e
      ChaosToTheRescue.logger.error("Failed to generate method code: #{e.message}")
      raise LLMRequestError, "Failed to generate method code: #{e.message}"
    end

    # Suggest a fix for an exception
    # @param context [Hash] context including :exception, :backtrace, :guidance, etc.
    # @return [Hash] with keys: :title, :diagnosis, :proposed_changes, :files_to_edit
    def suggest_fix(context)
      prompt = build_fix_suggestion_prompt(context)
      redacted_prompt = truncate_prompt(@redactor.redact(prompt))

      ChaosToTheRescue.logger.debug("Generating fix suggestion for #{context[:exception_class]}")

      response = call_llm(redacted_prompt)
      parse_fix_suggestion_response(response)
    rescue => e
      ChaosToTheRescue.logger.error("Failed to generate fix suggestion: #{e.message}")
      raise LLMRequestError, "Failed to generate fix suggestion: #{e.message}"
    end

    private

    def check_llm_availability!
      require "ruby_llm"
    rescue LoadError
      raise LLMNotAvailableError, <<~MSG
        RubyLLM is not available. To use ChaosToTheRescue's LLM features, add this to your Gemfile:

          gem "ruby_llm", "~> 0.1"

        Then run: bundle install
      MSG
    end

    def configure_ruby_llm!
      # Configure ruby_llm with API keys from our configuration or ENV
      RubyLLM.configure do |config|
        if ChaosToTheRescue.configuration.openai_api_key
          config.openai_api_key = ChaosToTheRescue.configuration.openai_api_key
        end

        if ChaosToTheRescue.configuration.anthropic_api_key
          config.anthropic_api_key = ChaosToTheRescue.configuration.anthropic_api_key
        end
      end
    rescue => e
      ChaosToTheRescue.logger.debug("Could not configure ruby_llm: #{e.message}")
      # Continue anyway - ruby_llm will try to use ENV vars
    end

    def call_llm(prompt)
      # Use RubyLLM to interact with the configured model
      model = ChaosToTheRescue.configuration.model

      chat = RubyLLM.chat(model: model)
      response = chat.ask(prompt)

      # Return the response content as a string
      response.content
    rescue => e
      raise LLMRequestError, "LLM call failed: #{e.message}"
    end

    def build_method_generation_prompt(context)
      <<~PROMPT
        You are a Ruby code generator. Generate a Ruby method implementation based on the following context:

        Class: #{context[:class_name]}
        Method name: #{context[:method_name]}
        Arguments: #{context[:args].inspect}
        Context: #{context[:additional_context] || "No additional context provided"}

        #{context[:guidance] ? "IMPORTANT GUIDANCE:\n#{context[:guidance]}\n" : ""}

        Requirements:
        1. Generate only valid Ruby code
        2. The method should be reasonable and safe
        3. Do not include any dangerous operations (file system access, network calls, etc.)
        4. Return a simple, working implementation
        #{context[:guidance] ? "5. Follow the guidance provided above carefully" : ""}

        Please respond in the following format:
        METHOD_NAME: <method_name>
        CODE:
        <ruby code here>
        EXPLANATION: <brief explanation of what the method does>
      PROMPT
    end

    def build_fix_suggestion_prompt(context)
      <<~PROMPT
        You are a Ruby debugging assistant. Analyze the following exception and suggest a fix:

        Exception class: #{context[:exception_class]}
        Exception message: #{context[:exception_message]}
        Backtrace:
        #{context[:backtrace]&.first(10)&.join("\n") || "No backtrace available"}

        #{"Additional guidance: #{context[:guidance]}" if context[:guidance]}

        Controller: #{context[:controller_name] || "N/A"}
        Action: #{context[:action_name] || "N/A"}

        Please respond in the following format:
        TITLE: <brief title for this fix>
        DIAGNOSIS: <explanation of what went wrong>
        PROPOSED_CHANGES:
        <description of changes to make>
        FILES_TO_EDIT:
        <list of files that should be modified>
      PROMPT
    end

    def parse_method_generation_response(response, method_name)
      # Parse the LLM response into structured data
      lines = response.split("\n")

      code_start = lines.index { |l| l.strip == "CODE:" }
      explanation_start = lines.index { |l| l.start_with?("EXPLANATION:") }

      {
        method_name: method_name,
        ruby_code: code_start ? lines[(code_start + 1)...explanation_start].join("\n").strip : "",
        explanation: explanation_start ? lines[explanation_start].sub("EXPLANATION:", "").strip : ""
      }
    end

    def parse_fix_suggestion_response(response)
      # Parse the LLM response into structured data
      lines = response.split("\n")

      title = lines.find { |l| l.start_with?("TITLE:") }&.sub("TITLE:", "")&.strip || "Suggested Fix"
      diagnosis_idx = lines.index { |l| l.start_with?("DIAGNOSIS:") }
      changes_idx = lines.index { |l| l.start_with?("PROPOSED_CHANGES:") }
      files_idx = lines.index { |l| l.start_with?("FILES_TO_EDIT:") }

      {
        title: title,
        diagnosis: diagnosis_idx ? lines[diagnosis_idx].sub("DIAGNOSIS:", "").strip : "",
        proposed_changes: (changes_idx && files_idx) ? lines[(changes_idx + 1)...files_idx].join("\n").strip : "",
        files_to_edit: files_idx ? lines[(files_idx + 1)..].map(&:strip).reject(&:empty?) : []
      }
    end

    def truncate_prompt(prompt)
      max_chars = ChaosToTheRescue.configuration.max_prompt_chars
      return prompt if prompt.length <= max_chars

      truncation_suffix = "\n[TRUNCATED]"
      truncate_at = max_chars - truncation_suffix.length

      ChaosToTheRescue.logger.warn("Prompt truncated from #{prompt.length} to #{max_chars} characters")
      prompt[0...truncate_at] + truncation_suffix
    end
  end
end
