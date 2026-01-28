# frozen_string_literal: true

module ChaosToTheRescue
  # Core module that provides method_missing-based LLM method generation
  module ChaosRescue
    def self.included(base)
      base.extend(ClassMethods)
      base.class_variable_set(:@@chaos_rescue_enabled, false)
      base.class_variable_set(:@@chaos_method_guidance, {})
    end

    # Class methods for enabling/disabling ChaosRescue per class
    module ClassMethods
      # Enable ChaosRescue for this class specifically
      def chaos_rescue_enabled!
        class_variable_set(:@@chaos_rescue_enabled, true)
      end

      # Disable ChaosRescue for this class specifically
      def chaos_rescue_disabled!
        class_variable_set(:@@chaos_rescue_enabled, false)
      end

      # Check if ChaosRescue is enabled for this class
      # @return [Boolean]
      def chaos_rescue_enabled?
        class_variable_get(:@@chaos_rescue_enabled)
      end

      # Add guidance for a method to help the LLM generate correct implementations
      # @param method_name [Symbol] the method name
      # @param guidance [String] guidance text for the LLM
      # @return [void]
      def chaos_guidance(method_name, guidance)
        guidance_hash = class_variable_get(:@@chaos_method_guidance)
        guidance_hash[method_name.to_sym] = guidance
        class_variable_set(:@@chaos_method_guidance, guidance_hash)
        ChaosToTheRescue.logger.debug("Added guidance for #{name}##{method_name}")
      end

      # Alias for adding guidance to existing methods
      alias_method :additional_chaos_guidance, :chaos_guidance

      # Get guidance for a method
      # @param method_name [Symbol] the method name
      # @return [String, nil] the guidance text or nil
      def chaos_method_guidance
        class_variable_get(:@@chaos_method_guidance)
      end

      # Verify a method call
      # @param method_name [Symbol] the method name
      # @param args [Array] arguments to pass
      # @param auto_apply [Boolean] whether to automatically apply fixes
      # @return [Verifier::VerificationResult]
      def verify_chaos(method_name, *args, auto_apply: false, **kwargs)
        verifier = Verifier.new
        instance = new
        verifier.verify(
          object: instance,
          method_name: method_name,
          args: args,
          kwargs: kwargs,
          auto_apply: auto_apply
        )
      end

      # Handle missing class methods by generating them via LLM
      def method_missing(method_name, *args, **kwargs, &block)
        # Check if enabled (globally or per-class)
        unless class_enabled?
          ChaosToTheRescue.logger.debug("ChaosRescue disabled for #{name}.#{method_name}")
          return super
        end

        # Check if method name is allowed
        unless ChaosToTheRescue.configuration.method_allowed?(method_name)
          ChaosToTheRescue.logger.debug("Method #{method_name} not in allowlist or patterns")
          return super
        end

        ChaosToTheRescue.logger.info("Attempting to generate class method: #{name}.#{method_name}")

        begin
          # Generate the method code via LLM
          result = generate_class_method(method_name, args, kwargs)

          # If auto_define_methods is enabled, define the method on the class
          if ChaosToTheRescue.configuration.auto_define_methods && result[:ruby_code]
            define_generated_class_method(method_name, result[:ruby_code])

            # Call the newly defined method
            ChaosToTheRescue.logger.info("🚀 Executing generated class method: #{name}.#{method_name}")
            if kwargs.empty?
              send(method_name, *args, &block)
            else
              send(method_name, *args, **kwargs, &block)
            end
          else
            # Return the generated code without executing it
            ChaosToTheRescue.logger.info("Generated class method code (not auto-defined): #{result[:ruby_code]}")
            result
          end
        rescue LLMClient::LLMNotAvailableError => e
          ChaosToTheRescue.logger.error("LLM not available: #{e.message}")
          raise
        rescue => e
          ChaosToTheRescue.logger.error("Failed to generate class method #{method_name}: #{e.message}")
          super
        end
      end

      # Properly handle respond_to? for missing class methods
      def respond_to_missing?(method_name, include_private = false)
        if class_enabled? && ChaosToTheRescue.configuration.method_allowed?(method_name)
          true
        else
          super
        end
      end

      private

      # Check if ChaosRescue is enabled for this class
      # @return [Boolean]
      def class_enabled?
        # Check global configuration first
        return false unless ChaosToTheRescue.configuration.enabled

        # Then check class-level setting
        chaos_rescue_enabled?
      end

      # Generate class method code via LLM client
      # @param method_name [Symbol] the method name
      # @param args [Array] the arguments passed
      # @param kwargs [Hash] the keyword arguments passed
      # @return [Hash] the generated method info
      def generate_class_method(method_name, args, kwargs)
        # Get guidance if available
        guidance = get_method_guidance(method_name)

        context = {
          method_name: method_name,
          class_name: name,
          class_method: true,
          args: args,
          kwargs: kwargs,
          guidance: guidance,
          additional_context: build_class_context_string(method_name, args, kwargs)
        }

        llm_client.generate_method_code(context)
      end

      # Define the generated class method
      # @param method_name [Symbol] the method name
      # @param code [String] the Ruby code to define
      def define_generated_class_method(method_name, code)
        ChaosToTheRescue.logger.info("🤖 Defining generated class method: #{name}.#{method_name}")
        ChaosToTheRescue.logger.debug("Generated code:\n#{code}")

        begin
          # WARNING: This executes LLM-generated code!
          # The code should contain a class definition that reopens the class and adds the class method
          # We eval it in the context of the main object to allow class definitions
          eval(code, TOPLEVEL_BINDING)

          ChaosToTheRescue.logger.info("✅ Successfully defined #{name}.#{method_name}")
        rescue => e
          ChaosToTheRescue.logger.error("❌ Failed to define class method #{method_name}: #{e.message}")
          ChaosToTheRescue.logger.error("Backtrace: #{e.backtrace.first(5).join("\n")}")
          raise SyntaxError, "Failed to define generated class method #{method_name}: #{e.message}"
        end
      end

      # Build a context string for class methods
      # @param method_name [Symbol] the method name
      # @param args [Array] the arguments
      # @param kwargs [Hash] the keyword arguments
      # @return [String] a descriptive context string
      def build_class_context_string(method_name, args, kwargs)
        parts = ["Class Method: #{method_name}"]
        parts << "Args: #{args.inspect}" unless args.empty?
        parts << "Kwargs: #{kwargs.inspect}" unless kwargs.empty?
        parts.join(", ")
      end

      # Get guidance for a method
      # @param method_name [Symbol] the method name
      # @return [String, nil] guidance text or nil
      def get_method_guidance(method_name)
        # Check class-level guidance first
        class_guidance = class_variable_get(:@@chaos_method_guidance)[method_name.to_sym]
        return class_guidance if class_guidance

        # Check global configuration guidance
        ChaosToTheRescue.configuration.method_guidance[method_name.to_sym]
      end

      # Get the LLM client instance
      # @return [LLMClient]
      def llm_client
        @llm_client ||= LLMClient.new
      end
    end

    private

    # Handle missing methods by generating them via LLM
    def method_missing(method_name, *args, **kwargs, &block)
      # Check if enabled (globally or per-class)
      unless enabled_for_class?
        ChaosToTheRescue.logger.debug("ChaosRescue disabled for #{self.class.name}##{method_name}")
        return super
      end

      # Check if method name is allowed
      unless ChaosToTheRescue.configuration.method_allowed?(method_name)
        ChaosToTheRescue.logger.debug("Method #{method_name} not in allowlist or patterns")
        return super
      end

      ChaosToTheRescue.logger.info("Attempting to generate method: #{self.class.name}##{method_name}")

      begin
        # Generate the method code via LLM
        result = generate_method(method_name, args, kwargs)

        # If auto_define_methods is enabled, define the method on the class
        if ChaosToTheRescue.configuration.auto_define_methods && result[:ruby_code]
          define_generated_method(method_name, result[:ruby_code])

          # Call the newly defined method
          ChaosToTheRescue.logger.info("🚀 Executing generated method: #{self.class.name}##{method_name}")
          if kwargs.empty?
            send(method_name, *args, &block)
          else
            send(method_name, *args, **kwargs, &block)
          end
        else
          # Return the generated code without executing it
          ChaosToTheRescue.logger.info("Generated method code (not auto-defined): #{result[:ruby_code]}")
          result
        end
      rescue LLMClient::LLMNotAvailableError => e
        ChaosToTheRescue.logger.error("LLM not available: #{e.message}")
        raise
      rescue => e
        ChaosToTheRescue.logger.error("Failed to generate method #{method_name}: #{e.message}")
        super
      end
    end

    # Properly handle respond_to? for missing methods
    def respond_to_missing?(method_name, include_private = false)
      if enabled_for_class? && ChaosToTheRescue.configuration.method_allowed?(method_name)
        true
      else
        super
      end
    end

    # Generate method code via LLM client
    # @param method_name [Symbol] the method name
    # @param args [Array] the arguments passed
    # @param kwargs [Hash] the keyword arguments passed
    # @return [Hash] the generated method info
    def generate_method(method_name, args, kwargs)
      # Get guidance if available
      guidance = self.class.respond_to?(:chaos_method_guidance) ?
                  self.class.chaos_method_guidance[method_name.to_sym] : nil
      guidance ||= ChaosToTheRescue.configuration.method_guidance[method_name.to_sym]

      context = {
        method_name: method_name,
        class_name: self.class.name,
        args: args,
        kwargs: kwargs,
        guidance: guidance,
        additional_context: build_context_string(method_name, args, kwargs)
      }

      llm_client.generate_method_code(context)
    end

    # Define the generated method on the singleton class
    # @param method_name [Symbol] the method name
    # @param code [String] the Ruby code to define
    def define_generated_method(method_name, code)
      ChaosToTheRescue.logger.info("🤖 Defining generated method: #{self.class.name}##{method_name}")
      ChaosToTheRescue.logger.debug("Generated code:\n#{code}")

      begin
        # WARNING: This executes LLM-generated code!
        # The code should contain a class definition that reopens the class and adds the method
        # We eval it in the context of the main object to allow class definitions
        eval(code, TOPLEVEL_BINDING)

        ChaosToTheRescue.logger.info("✅ Successfully defined #{self.class.name}##{method_name}")
      rescue => e
        ChaosToTheRescue.logger.error("❌ Failed to define method #{method_name}: #{e.message}")
        ChaosToTheRescue.logger.error("Backtrace: #{e.backtrace.first(5).join("\n")}")
        raise SyntaxError, "Failed to define generated method #{method_name}: #{e.message}"
      end
    end

    # Build a context string from method name and arguments
    # @param method_name [Symbol] the method name
    # @param args [Array] the arguments
    # @param kwargs [Hash] the keyword arguments
    # @return [String] a descriptive context string
    def build_context_string(method_name, args, kwargs)
      parts = ["Method: #{method_name}"]
      parts << "Args: #{args.inspect}" unless args.empty?
      parts << "Kwargs: #{kwargs.inspect}" unless kwargs.empty?
      parts.join(", ")
    end

    # Check if ChaosRescue is enabled for this class
    # @return [Boolean]
    def enabled_for_class?
      # Check global configuration first
      return false unless ChaosToTheRescue.configuration.enabled

      # Then check class-level setting
      self.class.chaos_rescue_enabled?
    end

    # Get the LLM client instance
    # @return [LLMClient]
    def llm_client
      @llm_client ||= LLMClient.new
    end
  end
end
