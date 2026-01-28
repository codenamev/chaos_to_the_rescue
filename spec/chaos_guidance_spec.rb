# frozen_string_literal: true

require "spec_helper"

RSpec.describe "ChaosGuidance" do
  let(:test_class) do
    Class.new do
      include ChaosToTheRescue::ChaosRescue

      def self.name
        "Calculator"
      end

      chaos_rescue_enabled!
    end
  end

  before do
    ChaosToTheRescue.reset_configuration!
    ChaosToTheRescue.configure do |config|
      config.enabled = true
      config.allow_everything!
    end
  end

  describe ".chaos_guidance" do
    it "stores guidance for a method" do
      test_class.chaos_guidance :pow, "Handle negative bases correctly"

      expect(test_class.chaos_method_guidance[:pow]).to eq("Handle negative bases correctly")
    end

    it "allows multiple guidance entries" do
      test_class.chaos_guidance :pow, "Handle negative bases correctly"
      test_class.chaos_guidance :sqrt, "Handle negative numbers by returning complex numbers"

      expect(test_class.chaos_method_guidance[:pow]).to eq("Handle negative bases correctly")
      expect(test_class.chaos_method_guidance[:sqrt]).to eq("Handle negative numbers by returning complex numbers")
    end

    it "can be called with additional_chaos_guidance alias" do
      test_class.additional_chaos_guidance :divide, "Handle division by zero gracefully"

      expect(test_class.chaos_method_guidance[:divide]).to eq("Handle division by zero gracefully")
    end
  end

  describe ".chaos_method_guidance" do
    it "returns the guidance hash" do
      test_class.chaos_guidance :pow, "Test guidance"

      guidance = test_class.chaos_method_guidance

      expect(guidance).to be_a(Hash)
      expect(guidance[:pow]).to eq("Test guidance")
    end
  end

  describe ".verify_chaos" do
    let(:mock_verifier) { instance_double(ChaosToTheRescue::Verifier) }
    let(:mock_result) { instance_double(ChaosToTheRescue::Verifier::VerificationResult, success: true) }

    before do
      allow(ChaosToTheRescue::Verifier).to receive(:new).and_return(mock_verifier)
      allow(test_class).to receive(:new).and_return(test_class.allocate)
    end

    it "verifies a method call on a new instance" do
      expect(mock_verifier).to receive(:verify).with(
        object: anything,
        method_name: :pow,
        args: [5, 2],
        kwargs: {},
        auto_apply: false
      ).and_return(mock_result)

      result = test_class.verify_chaos(:pow, 5, 2)

      expect(result).to eq(mock_result)
    end

    it "supports auto_apply option" do
      expect(mock_verifier).to receive(:verify).with(
        object: anything,
        method_name: :pow,
        args: [5, 2],
        kwargs: {},
        auto_apply: true
      ).and_return(mock_result)

      test_class.verify_chaos(:pow, 5, 2, auto_apply: true)
    end

    it "supports keyword arguments" do
      expect(mock_verifier).to receive(:verify).with(
        object: anything,
        method_name: :calculate,
        args: [],
        kwargs: {x: 10, y: 20},
        auto_apply: false
      ).and_return(mock_result)

      test_class.verify_chaos(:calculate, x: 10, y: 20)
    end
  end

  describe "guidance in method generation" do
    let(:mock_llm_client) { instance_double(ChaosToTheRescue::LLMClient) }
    let(:mock_response) do
      {
        method_name: :pow,
        ruby_code: "class Calculator\n  def pow(base, exponent)\n    base ** exponent\n  end\nend",
        explanation: "Calculates power"
      }
    end

    before do
      allow(ChaosToTheRescue::LLMClient).to receive(:new).and_return(mock_llm_client)
      ChaosToTheRescue.configure do |config|
        config.auto_define_methods = true
      end
    end

    it "includes class-level guidance when generating methods" do
      test_class.chaos_guidance :pow, "Handle negative bases: (-5)^2 = 25, (-5)^3 = -125"

      expect(mock_llm_client).to receive(:generate_method_code) do |context|
        expect(context[:guidance]).to eq("Handle negative bases: (-5)^2 = 25, (-5)^3 = -125")
        mock_response
      end

      instance = test_class.new
      allow(instance).to receive(:send).with(:pow, 5, 2).and_return(25)

      begin
        instance.pow(5, 2)
      rescue NoMethodError
        # Expected if method generation fails in test
      end
    end

    it "includes global guidance when no class-level guidance exists" do
      ChaosToTheRescue.configuration.method_guidance[:sqrt] = "Handle negative numbers carefully"

      expect(mock_llm_client).to receive(:generate_method_code) do |context|
        expect(context[:guidance]).to eq("Handle negative numbers carefully")
        mock_response.merge(method_name: :sqrt)
      end

      instance = test_class.new
      allow(instance).to receive(:send).with(:sqrt, 16).and_return(4)

      begin
        instance.sqrt(16)
      rescue NoMethodError
        # Expected if method generation fails in test
      end
    end

    it "prefers class-level guidance over global guidance" do
      ChaosToTheRescue.configuration.method_guidance[:pow] = "Global guidance"
      test_class.chaos_guidance :pow, "Class-specific guidance"

      expect(mock_llm_client).to receive(:generate_method_code) do |context|
        expect(context[:guidance]).to eq("Class-specific guidance")
        mock_response
      end

      instance = test_class.new
      allow(instance).to receive(:send).with(:pow, 5, 2).and_return(25)

      begin
        instance.pow(5, 2)
      rescue NoMethodError
        # Expected if method generation fails in test
      end
    end
  end
end
