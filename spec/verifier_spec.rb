# frozen_string_literal: true

require "spec_helper"

RSpec.describe ChaosToTheRescue::Verifier do
  let(:verifier) { described_class.new }
  let(:mock_llm_client) { instance_double(ChaosToTheRescue::LLMClient) }

  before do
    allow(ChaosToTheRescue::LLMClient).to receive(:new).and_return(mock_llm_client)
  end

  describe "#verify" do
    let(:test_class) do
      Class.new do
        include ChaosToTheRescue::ChaosRescue

        def self.name
          "TestCalculator"
        end

        def pow(base, exponent)
          # Buggy implementation - always returns positive
          base.abs**exponent
        end
      end
    end

    context "when method output is correct" do
      it "returns a successful verification result" do
        allow(mock_llm_client).to receive(:send).with(:call_llm, anything).and_return(
          "SUCCESS: true\nDIAGNOSIS: The result is correct. 5^2 = 25."
        )

        result = verifier.verify(
          object: test_class.new,
          method_name: :pow,
          args: [5, 2]
        )

        expect(result).to be_passed
        expect(result.success).to be true
        expect(result.diagnosis).to include("correct")
      end
    end

    context "when method output is incorrect" do
      it "returns a failed verification result with diagnosis" do
        allow(mock_llm_client).to receive(:send).with(:call_llm, anything).and_return(
          <<~RESPONSE
            SUCCESS: false
            DIAGNOSIS: The result is incorrect. (-5)^2 should equal 25, but the implementation uses abs which always returns positive.
            SUGGESTION: The result should be 25
            FIXED_CODE:
            class TestCalculator
              def pow(base, exponent)
                base ** exponent
              end
            end
          RESPONSE
        )

        result = verifier.verify(
          object: test_class.new,
          method_name: :pow,
          args: [-5, 2]
        )

        expect(result).to be_failed
        expect(result.success).to be false
        expect(result.diagnosis).to include("incorrect")
        expect(result.suggestion).to include("25")
        expect(result.fixed_code).to include("base ** exponent")
      end

      it "applies fix automatically when auto_apply is true" do
        allow(mock_llm_client).to receive(:send).with(:call_llm, anything).and_return(
          <<~RESPONSE
            SUCCESS: false
            DIAGNOSIS: Incorrect implementation
            SUGGESTION: Fix needed
            FIXED_CODE:
            class TestCalculator
              def pow(base, exponent)
                base ** exponent
              end
            end
          RESPONSE
        )

        expect(ChaosToTheRescue.logger).to receive(:info).with(/Auto-applied fix/)

        result = verifier.verify(
          object: test_class.new,
          method_name: :pow,
          args: [-5, 2],
          auto_apply: true
        )

        expect(result).to be_failed
      end
    end

    context "with method guidance" do
      let(:test_class_with_guidance) do
        Class.new do
          include ChaosToTheRescue::ChaosRescue

          def self.name
            "GuidedCalculator"
          end

          chaos_guidance :pow, "Handle negative bases: (-5)^2 = 25, (-5)^3 = -125"

          def pow(base, exponent)
            base**exponent
          end
        end
      end

      it "includes guidance in the verification prompt" do
        expect(mock_llm_client).to receive(:send).with(:call_llm, /Handle negative bases/) do |_method, prompt|
          expect(prompt).to include("Handle negative bases")
          "SUCCESS: true\nDIAGNOSIS: Correct"
        end

        verifier.verify(
          object: test_class_with_guidance.new,
          method_name: :pow,
          args: [-5, 2]
        )
      end
    end

    context "with expected result" do
      it "includes expected result in verification" do
        expect(mock_llm_client).to receive(:send).with(:call_llm, /Expected Result: 25/) do
          "SUCCESS: true\nDIAGNOSIS: Result matches expected"
        end

        verifier.verify(
          object: test_class.new,
          method_name: :pow,
          args: [5, 2],
          expected: 25
        )
      end
    end
  end

  describe "#verify_block" do
    let(:test_class) do
      Class.new do
        include ChaosToTheRescue::ChaosRescue

        def self.name
          "BlockCalculator"
        end

        def add(a, b)
          a + b
        end
      end
    end

    it "verifies a method call from a block" do
      allow(mock_llm_client).to receive(:send).with(:call_llm, anything).and_return(
        "SUCCESS: true\nDIAGNOSIS: Correct addition"
      )

      calculator = test_class.new
      result = verifier.verify_block { calculator.add(2, 3) }

      expect(result).to be_passed
    end
  end

  describe "VerificationResult" do
    it "provides passed? and failed? helper methods" do
      passed_result = described_class::VerificationResult.new(success: true, diagnosis: "OK", actual_result: 42)
      failed_result = described_class::VerificationResult.new(success: false, diagnosis: "Error", actual_result: 0)

      expect(passed_result).to be_passed
      expect(passed_result).not_to be_failed

      expect(failed_result).to be_failed
      expect(failed_result).not_to be_passed
    end
  end
end
