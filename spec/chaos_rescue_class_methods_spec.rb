# frozen_string_literal: true

require "spec_helper"

RSpec.describe ChaosToTheRescue::ChaosRescue, "class methods" do
  let(:test_class) do
    Class.new do
      include ChaosToTheRescue::ChaosRescue

      def self.name
        "TestClass"
      end

      def self.existing_class_method(x)
        x * 2
      end
    end
  end

  before do
    ChaosToTheRescue.reset_configuration!
    test_class.chaos_rescue_disabled!
  end

  describe "class method_missing" do
    context "when ChaosRescue is disabled globally" do
      it "raises NoMethodError for missing class methods" do
        test_class.chaos_rescue_enabled!

        expect do
          test_class.nonexistent_method
        end.to raise_error(NoMethodError)
      end
    end

    context "when ChaosRescue is disabled at class level" do
      it "raises NoMethodError for missing class methods" do
        ChaosToTheRescue.configure { |c| c.enabled = true }
        test_class.chaos_rescue_disabled!

        expect do
          test_class.nonexistent_method
        end.to raise_error(NoMethodError)
      end
    end

    context "when ChaosRescue is enabled" do
      before do
        ChaosToTheRescue.configure { |c| c.enabled = true }
        test_class.chaos_rescue_enabled!
      end

      context "when method name is not allowed" do
        before do
          ChaosToTheRescue.configure do |c|
            c.enabled = true
            c.allowed_method_name_patterns = [/^allowed_/]
            c.allowlist = []
          end
        end

        it "raises NoMethodError" do
          expect do
            test_class.not_allowed_method
          end.to raise_error(NoMethodError)
        end
      end

      context "when method name is allowed" do
        before do
          ChaosToTheRescue.configure do |c|
            c.enabled = true
            c.allowed_method_name_patterns = [/.*/] # Allow all
          end
        end

        context "when LLM is not available" do
          before do
            allow_any_instance_of(ChaosToTheRescue::LLMClient).to receive(:generate_method_code)
              .and_raise(ChaosToTheRescue::LLMClient::LLMNotAvailableError, "No API key")
          end

          it "raises LLMNotAvailableError" do
            expect do
              test_class.missing_method(1, 2)
            end.to raise_error(ChaosToTheRescue::LLMClient::LLMNotAvailableError)
          end
        end

        context "when LLM is available" do
          let(:generated_code) { "def self.missing_method(a, b); a + b; end" }
          let(:mock_llm_client) { instance_double(ChaosToTheRescue::LLMClient) }

          before do
            # Mock the LLMClient initialization to avoid requiring ruby_llm
            allow(ChaosToTheRescue::LLMClient).to receive(:new).and_return(mock_llm_client)
            allow(mock_llm_client).to receive(:generate_method_code)
              .and_return({
                ruby_code: generated_code,
                explanation: "Adds two numbers"
              })
          end

          context "with auto_define_methods disabled" do
            before do
              ChaosToTheRescue.configure { |c| c.auto_define_methods = false }
            end

            it "returns the generated code without defining the method" do
              result = test_class.missing_method(1, 2)
              expect(result).to eq({
                ruby_code: generated_code,
                explanation: "Adds two numbers"
              })

              # Method should not be defined
              expect(test_class.singleton_methods).not_to include(:missing_method)
            end
          end

          context "with auto_define_methods enabled" do
            before do
              ChaosToTheRescue.configure { |c| c.auto_define_methods = true }
            end

            it "defines the method on the class and raises NotImplementedError" do
              expect do
                test_class.missing_method(1, 2)
              end.to raise_error(NotImplementedError, /Auto-execution/)

              # Method should be defined
              expect(test_class.singleton_methods).to include(:missing_method)
            end

            it "passes context to LLM client with class_method flag" do
              expect(mock_llm_client).to receive(:generate_method_code)
                .with(hash_including(
                  method_name: :calculate,
                  class_name: "TestClass",
                  class_method: true,
                  args: [5, 10],
                  kwargs: {}
                ))
                .and_return({ruby_code: "def self.calculate(a, b); a + b; end"})

              expect do
                test_class.calculate(5, 10)
              end.to raise_error(NotImplementedError)
            end

            it "handles keyword arguments" do
              expect(mock_llm_client).to receive(:generate_method_code)
                .with(hash_including(
                  method_name: :calculate,
                  args: [5],
                  kwargs: {multiplier: 2}
                ))
                .and_return({ruby_code: "def self.calculate(a, multiplier:); a * multiplier; end"})

              expect do
                test_class.calculate(5, multiplier: 2)
              end.to raise_error(NotImplementedError)
            end
          end
        end
      end
    end

    context "existing class methods" do
      it "does not intercept existing class methods" do
        ChaosToTheRescue.configure { |c| c.enabled = true }
        test_class.chaos_rescue_enabled!

        expect(test_class.existing_class_method(5)).to eq(10)
      end
    end
  end

  describe ".respond_to_missing?" do
    context "when ChaosRescue is enabled" do
      before do
        ChaosToTheRescue.configure do |c|
          c.enabled = true
          c.allowed_method_name_patterns = [/^allowed_/]
        end
        test_class.chaos_rescue_enabled!
      end

      it "returns true for allowed class method names" do
        expect(test_class.respond_to?(:allowed_method)).to be true
      end

      it "returns false for non-allowed class method names" do
        expect(test_class.respond_to?(:not_allowed_method)).to be false
      end
    end

    context "when ChaosRescue is disabled" do
      it "returns false for missing class methods" do
        expect(test_class.respond_to?(:missing_method)).to be false
      end
    end
  end
end
