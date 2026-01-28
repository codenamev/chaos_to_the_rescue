# frozen_string_literal: true

module ChaosToTheRescue
  # Verifies that method outputs match expected behavior using LLM analysis
  class Verifier
    # Result of a verification check
    VerificationResult = Struct.new(:success, :diagnosis, :suggestion, :fixed_code, :actual_result, keyword_init: true) do
      def passed?
        success
      end

      def failed?
        !success
      end
    end

    def initialize
      @llm_client = LLMClient.new
      @redactor = Redactor.new
    end

    # Verify a method call's output
    # @param object [Object] the object to call the method on
    # @param method_name [Symbol] the method to call
    # @param args [Array] arguments to pass
    # @param kwargs [Hash] keyword arguments to pass
    # @param expected [Object] optional expected result (if known)
    # @param auto_apply [Boolean] whether to automatically apply fixes
    # @return [VerificationResult]
    def verify(object:, method_name:, args: [], kwargs: {}, expected: nil, auto_apply: false)
      ChaosToTheRescue.logger.info("🔍 Verifying #{object.class.name}##{method_name}")

      # Call the method and capture the result
      actual_result = if kwargs.empty?
        object.send(method_name, *args)
      else
        object.send(method_name, *args, **kwargs)
      end

      # Get any stored guidance for this method
      guidance = get_method_guidance(object.class, method_name)

      # Get the method source if possible
      method_source = extract_method_source(object.class, method_name)

      # Ask LLM to verify the result
      verification = verify_with_llm(
        class_name: object.class.name,
        method_name: method_name,
        args: args,
        kwargs: kwargs,
        actual_result: actual_result,
        expected_result: expected,
        guidance: guidance,
        method_source: method_source
      )

      if verification[:success]
        ChaosToTheRescue.logger.info("✅ Verification passed for #{object.class.name}##{method_name}")
        VerificationResult.new(
          success: true,
          diagnosis: verification[:diagnosis],
          actual_result: actual_result
        )
      else
        ChaosToTheRescue.logger.warn("❌ Verification failed for #{object.class.name}##{method_name}")
        ChaosToTheRescue.logger.warn("Diagnosis: #{verification[:diagnosis]}")

        result = VerificationResult.new(
          success: false,
          diagnosis: verification[:diagnosis],
          suggestion: verification[:suggestion],
          fixed_code: verification[:fixed_code],
          actual_result: actual_result
        )

        # Auto-apply fix if requested
        if auto_apply && verification[:fixed_code]
          apply_fix(object.class, method_name, verification[:fixed_code])
          ChaosToTheRescue.logger.info("🔧 Auto-applied fix for #{object.class.name}##{method_name}")
        end

        result
      end
    rescue => e
      ChaosToTheRescue.logger.error("Failed to verify method: #{e.message}")
      VerificationResult.new(
        success: false,
        diagnosis: "Verification failed: #{e.message}",
        actual_result: actual_result
      )
    end

    # Verify a method call using a block
    # @param auto_apply [Boolean] whether to automatically apply fixes
    # @yield the method call to verify
    # @return [VerificationResult]
    def verify_block(auto_apply: false, &block)
      # Use TracePoint to capture the method call
      method_info = capture_method_call(&block)

      verify(
        object: method_info[:object],
        method_name: method_info[:method_name],
        args: method_info[:args],
        kwargs: method_info[:kwargs],
        auto_apply: auto_apply
      )
    end

    private

    # Capture method call information using TracePoint
    def capture_method_call(&block)
      captured = nil

      trace = TracePoint.new(:call) do |tp|
        captured = {
          object: tp.self,
          method_name: tp.method_id,
          args: tp.binding.local_variables.map { |v| tp.binding.local_variable_get(v) }.compact,
          kwargs: {}
        }
        trace.disable
      end

      trace.enable
      result = block.call
      trace.disable

      captured[:result] = result
      captured
    end

    # Get guidance for a method
    def get_method_guidance(klass, method_name)
      return nil unless klass.respond_to?(:chaos_method_guidance)

      klass.chaos_method_guidance[method_name]
    end

    # Extract method source code
    def extract_method_source(klass, method_name)
      method = klass.instance_method(method_name)
      source_location = method.source_location
      return nil unless source_location

      file_path, line_number = source_location
      return nil unless File.exist?(file_path)

      # Read the file and extract the method
      lines = File.readlines(file_path)
      method_lines = extract_method_lines(lines, line_number)

      method_lines.join
    rescue => e
      ChaosToTheRescue.logger.debug("Could not extract method source: #{e.message}")
      nil
    end

    # Extract method lines from source file
    def extract_method_lines(lines, start_line)
      result = []
      indent_level = nil
      in_method = false

      lines[start_line - 1..].each do |line|
        if line.strip.start_with?("def ")
          in_method = true
          indent_level = line.index("def")
          result << line
        elsif in_method
          current_indent = line.index(/\S/)
          if current_indent && current_indent <= indent_level && line.strip == "end"
            result << line
            break
          else
            result << line
          end
        end
      end

      result
    end

    # Verify with LLM
    def verify_with_llm(class_name:, method_name:, args:, kwargs:, actual_result:, expected_result:, guidance:, method_source:)
      prompt = build_verification_prompt(
        class_name: class_name,
        method_name: method_name,
        args: args,
        kwargs: kwargs,
        actual_result: actual_result,
        expected_result: expected_result,
        guidance: guidance,
        method_source: method_source
      )

      redacted_prompt = @redactor.redact(prompt)
      response = @llm_client.send(:call_llm, redacted_prompt)

      parse_verification_response(response)
    end

    # Build verification prompt
    def build_verification_prompt(class_name:, method_name:, args:, kwargs:, actual_result:, expected_result:, guidance:, method_source:)
      <<~PROMPT
        You are a Ruby code verification assistant. Analyze whether a method's output is correct.

        Class: #{class_name}
        Method: #{method_name}
        Arguments: #{args.inspect}
        #{"Keyword Arguments: #{kwargs.inspect}" unless kwargs.empty?}

        Actual Result: #{actual_result.inspect}
        #{"Expected Result: #{expected_result.inspect}" if expected_result}

        #{guidance ? "Method Guidance:\n#{guidance}\n" : ""}

        #{method_source ? "Method Source:\n```ruby\n#{method_source}\n```\n" : ""}

        Based on the method name, arguments, and any provided guidance, determine if the actual result is correct.

        Please respond in the following format:
        SUCCESS: <true or false>
        DIAGNOSIS: <explanation of whether the result is correct or what went wrong>
        SUGGESTION: <if incorrect, suggest what the correct result should be>
        FIXED_CODE:
        <if incorrect and you have the source, provide fixed Ruby code>
      PROMPT
    end

    # Parse verification response
    def parse_verification_response(response)
      lines = response.split("\n")

      success_line = lines.find { |l| l.start_with?("SUCCESS:") }
      success = success_line&.include?("true") || false

      diagnosis_line = lines.find { |l| l.start_with?("DIAGNOSIS:") }
      diagnosis = diagnosis_line&.sub("DIAGNOSIS:", "")&.strip || "No diagnosis provided"

      suggestion_line = lines.find { |l| l.start_with?("SUGGESTION:") }
      suggestion = suggestion_line&.sub("SUGGESTION:", "")&.strip

      # Extract fixed code if present
      code_start = lines.index { |l| l.strip == "FIXED_CODE:" }
      fixed_code = if code_start
        lines[(code_start + 1)..].join("\n").strip
      else
        nil
      end

      {
        success: success,
        diagnosis: diagnosis,
        suggestion: suggestion,
        fixed_code: fixed_code
      }
    end

    # Apply a fix to a method
    def apply_fix(klass, method_name, fixed_code)
      ChaosToTheRescue.logger.info("🔧 Applying fix to #{klass.name}##{method_name}")
      ChaosToTheRescue.logger.debug("Fixed code:\n#{fixed_code}")

      begin
        # WARNING: This executes LLM-generated code!
        eval(fixed_code, TOPLEVEL_BINDING)
        ChaosToTheRescue.logger.info("✅ Successfully applied fix to #{klass.name}##{method_name}")
      rescue => e
        ChaosToTheRescue.logger.error("❌ Failed to apply fix: #{e.message}")
        raise
      end
    end
  end
end
