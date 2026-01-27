# frozen_string_literal: true

require "spec_helper"

RSpec.describe "allow_everything! integration" do
  let(:test_class) do
    Class.new do
      include ChaosToTheRescue::ChaosRescue

      def self.name
        "Calculator"
      end
    end
  end

  before do
    ChaosToTheRescue.reset_configuration!
  end

  it "allows any method name after calling allow_everything!" do
    # Configure with allow_everything!
    ChaosToTheRescue.configure do |config|
      config.enabled = true
      config.allow_everything!
    end

    test_class.chaos_rescue_enabled!

    # Mock the LLM client
    mock_llm_client = instance_double(ChaosToTheRescue::LLMClient)
    allow(ChaosToTheRescue::LLMClient).to receive(:new).and_return(mock_llm_client)
    allow(mock_llm_client).to receive(:generate_method_code).and_return({
      ruby_code: "def divide(a, b); a / b; end",
      explanation: "Divides two numbers"
    })

    # Any method name should be allowed
    instance = test_class.new
    expect(instance.respond_to?(:divide)).to be true
    expect(instance.respond_to?(:anything)).to be true
    expect(instance.respond_to?(:any_method_at_all)).to be true
  end

  it "works with both instance and class methods" do
    ChaosToTheRescue.configure do |config|
      config.enabled = true
      config.allow_everything!
    end

    test_class.chaos_rescue_enabled!

    # Mock the LLM client
    mock_llm_client = instance_double(ChaosToTheRescue::LLMClient)
    allow(ChaosToTheRescue::LLMClient).to receive(:new).and_return(mock_llm_client)
    allow(mock_llm_client).to receive(:generate_method_code).and_return({
      ruby_code: "def some_method; end",
      explanation: "A method"
    })

    # Instance methods
    instance = test_class.new
    expect(instance.respond_to?(:any_instance_method)).to be true

    # Class methods
    expect(test_class.respond_to?(:any_class_method)).to be true
  end

  it "replaces previous patterns when called" do
    # First set specific patterns
    ChaosToTheRescue.configure do |config|
      config.enabled = true
      config.allowed_method_name_patterns = [/^calc_/]
    end

    test_class.chaos_rescue_enabled!

    instance = test_class.new
    expect(instance.respond_to?(:calc_something)).to be true
    expect(instance.respond_to?(:divide)).to be false

    # Now allow everything
    ChaosToTheRescue.configuration.allow_everything!

    expect(instance.respond_to?(:divide)).to be true
    expect(instance.respond_to?(:anything_else)).to be true
  end
end
