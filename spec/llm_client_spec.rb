# frozen_string_literal: true

require "spec_helper"

RSpec.describe ChaosToTheRescue::LLMClient do
  before do
    ChaosToTheRescue.reset_configuration!
    ChaosToTheRescue.configure do |config|
      config.enabled = true
      config.max_prompt_chars = 1000
    end
  end

  # Stub the LLM availability check for most tests
  let(:client) do
    instance = described_class.allocate
    allow(instance).to receive(:check_llm_availability!).and_return(true)
    instance.send(:initialize)
    instance
  end

  describe "#initialize" do
    context "when ruby_llm is not available" do
      it "raises LLMNotAvailableError" do
        # Simulate ruby_llm not being available by stubbing the require
        allow_any_instance_of(described_class).to receive(:require).with("ruby_llm").and_raise(LoadError)

        expect { described_class.new }.to raise_error(
          ChaosToTheRescue::LLMClient::LLMNotAvailableError,
          /RubyLLM is not available/
        )
      end
    end
  end

  describe "#generate_method_code" do
    let(:context) do
      {
        method_name: :calc_sum,
        class_name: "Calculator",
        args: [1, 2, 3],
        additional_context: "Calculate sum of numbers"
      }
    end

    before do
      # Stub the LLM availability check and call
      allow(client).to receive(:check_llm_availability!).and_return(true)
      allow(client).to receive(:call_llm).and_return(
        "METHOD_NAME: calc_sum\nCODE:\ndef calc_sum(*args)\n  args.sum\nend\nEXPLANATION: Sums all arguments"
      )
    end

    it "builds a method generation prompt" do
      expect(client).to receive(:call_llm) do |prompt|
        expect(prompt).to include("Calculator")
        expect(prompt).to include("calc_sum")
        expect(prompt).to include("[1, 2, 3]")
      end.and_return("METHOD_NAME: calc_sum\nCODE:\ncode\nEXPLANATION: desc")

      client.generate_method_code(context)
    end

    it "redacts sensitive information in prompt" do
      context[:additional_context] = 'API_KEY="secret123"'

      expect(client).to receive(:call_llm) do |prompt|
        expect(prompt).to include("[REDACTED]")
        expect(prompt).not_to include("secret123")
      end.and_return("METHOD_NAME: calc_sum\nCODE:\ncode\nEXPLANATION: desc")

      client.generate_method_code(context)
    end

    it "truncates long prompts" do
      long_context = "x" * 2000
      context[:additional_context] = long_context

      expect(client).to receive(:call_llm) do |prompt|
        expect(prompt.length).to be <= 1000
        expect(prompt).to include("[TRUNCATED]")
      end.and_return("METHOD_NAME: calc_sum\nCODE:\ncode\nEXPLANATION: desc")

      client.generate_method_code(context)
    end

    it "returns structured method data" do
      result = client.generate_method_code(context)

      expect(result).to be_a(Hash)
      expect(result[:method_name]).to eq(:calc_sum)
      expect(result[:ruby_code]).to include("def calc_sum")
      expect(result[:explanation]).to include("Sums")
    end

    it "logs generation attempt" do
      expect(ChaosToTheRescue.logger).to receive(:debug).with(/Generating method code/)

      client.generate_method_code(context)
    end

    context "when LLM call fails" do
      before do
        allow(client).to receive(:call_llm).and_raise(StandardError, "API error")
      end

      it "raises LLMRequestError" do
        expect { client.generate_method_code(context) }.to raise_error(
          ChaosToTheRescue::LLMClient::LLMRequestError,
          /Failed to generate method code/
        )
      end

      it "logs the error" do
        expect(ChaosToTheRescue.logger).to receive(:error).with(/Failed to generate method code/)

        begin
          client.generate_method_code(context)
        rescue ChaosToTheRescue::LLMClient::LLMRequestError
          # Expected error
        end
      end
    end
  end

  describe "#suggest_fix" do
    let(:context) do
      {
        exception_class: "NoMethodError",
        exception_message: "undefined method `foo' for #<Bar:0x00>",
        backtrace: ["/app/models/bar.rb:10:in `baz'"],
        guidance: "Check if method exists",
        controller_name: "BarsController",
        action_name: "show"
      }
    end

    before do
      allow(client).to receive(:check_llm_availability!).and_return(true)
      allow(client).to receive(:call_llm).and_return(
        "TITLE: Fix NoMethodError\nDIAGNOSIS: Method not defined\nPROPOSED_CHANGES:\nAdd method\nFILES_TO_EDIT:\napp/models/bar.rb"
      )
    end

    it "builds a fix suggestion prompt" do
      expect(client).to receive(:call_llm) do |prompt|
        expect(prompt).to include("NoMethodError")
        expect(prompt).to include("undefined method")
        expect(prompt).to include("Check if method exists")
      end.and_return("TITLE: Fix\nDIAGNOSIS: Issue\nPROPOSED_CHANGES:\nChanges\nFILES_TO_EDIT:\nfile.rb")

      client.suggest_fix(context)
    end

    it "redacts sensitive information in prompt" do
      context[:exception_message] = 'API_KEY="secret123" not found'

      expect(client).to receive(:call_llm) do |prompt|
        expect(prompt).to include("[REDACTED]")
        expect(prompt).not_to include("secret123")
      end.and_return("TITLE: Fix\nDIAGNOSIS: Issue\nPROPOSED_CHANGES:\nChanges\nFILES_TO_EDIT:\nfile.rb")

      client.suggest_fix(context)
    end

    it "returns structured suggestion data" do
      result = client.suggest_fix(context)

      expect(result).to be_a(Hash)
      expect(result[:title]).to eq("Fix NoMethodError")
      expect(result[:diagnosis]).to eq("Method not defined")
      expect(result[:proposed_changes]).to include("Add method")
      expect(result[:files_to_edit]).to include("app/models/bar.rb")
    end

    it "logs suggestion attempt" do
      expect(ChaosToTheRescue.logger).to receive(:debug).with(/Generating fix suggestion/)

      client.suggest_fix(context)
    end

    context "when LLM call fails" do
      before do
        allow(client).to receive(:call_llm).and_raise(StandardError, "API error")
      end

      it "raises LLMRequestError" do
        expect { client.suggest_fix(context) }.to raise_error(
          ChaosToTheRescue::LLMClient::LLMRequestError,
          /Failed to generate fix suggestion/
        )
      end
    end
  end
end
