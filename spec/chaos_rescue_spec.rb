# frozen_string_literal: true

require "spec_helper"

RSpec.describe ChaosToTheRescue::ChaosRescue do
  let(:test_class) do
    Class.new do
      include ChaosToTheRescue::ChaosRescue

      def self.name
        "TestClass"
      end
    end
  end

  let(:instance) { test_class.new }

  before do
    ChaosToTheRescue.reset_configuration!
  end

  describe "class methods" do
    describe ".chaos_rescue_enabled!" do
      it "enables ChaosRescue for the class" do
        expect(test_class.chaos_rescue_enabled?).to be false

        test_class.chaos_rescue_enabled!

        expect(test_class.chaos_rescue_enabled?).to be true
      end
    end

    describe ".chaos_rescue_disabled!" do
      it "disables ChaosRescue for the class" do
        test_class.chaos_rescue_enabled!
        expect(test_class.chaos_rescue_enabled?).to be true

        test_class.chaos_rescue_disabled!

        expect(test_class.chaos_rescue_enabled?).to be false
      end
    end

    describe ".chaos_rescue_enabled?" do
      it "returns false by default" do
        expect(test_class.chaos_rescue_enabled?).to be false
      end

      it "returns true after being enabled" do
        test_class.chaos_rescue_enabled!
        expect(test_class.chaos_rescue_enabled?).to be true
      end
    end
  end

  describe "#method_missing" do
    context "when gem is globally disabled" do
      before do
        ChaosToTheRescue.configure { |c| c.enabled = false }
        test_class.chaos_rescue_enabled!
      end

      it "raises NoMethodError for missing methods" do
        expect { instance.undefined_method }.to raise_error(NoMethodError)
      end
    end

    context "when class-level is disabled" do
      before do
        ChaosToTheRescue.configure { |c| c.enabled = true }
        test_class.chaos_rescue_disabled!
      end

      it "raises NoMethodError for missing methods" do
        expect { instance.undefined_method }.to raise_error(NoMethodError)
      end
    end

    context "when both globally and class-level enabled" do
      before do
        ChaosToTheRescue.configure do |config|
          config.enabled = true
          config.allowed_method_name_patterns = [/^calc_/]
        end
        test_class.chaos_rescue_enabled!
      end

      context "when method is not in allowlist" do
        it "raises NoMethodError" do
          expect { instance.not_allowed_method }.to raise_error(NoMethodError)
        end

        it "logs that method is not allowed" do
          expect(ChaosToTheRescue.logger).to receive(:debug).with(/not in allowlist/)

          begin
            instance.not_allowed_method
          rescue NoMethodError
            # Expected
          end
        end
      end

      context "when method is in allowlist" do
        before do
          ChaosToTheRescue.configure { |c| c.allowlist = [:special_method] }
        end

        it "attempts to generate the method" do
          llm_client = instance_double(ChaosToTheRescue::LLMClient)
          allow(instance).to receive(:llm_client).and_return(llm_client)

          expect(llm_client).to receive(:generate_method_code).with(
            hash_including(method_name: :special_method)
          ).and_return({method_name: :special_method, ruby_code: "def special_method; 42; end", explanation: "Returns 42"})

          expect(ChaosToTheRescue.logger).to receive(:info).with(/Attempting to generate method/).at_least(:once)
          allow(ChaosToTheRescue.logger).to receive(:info) # Allow other info calls

          begin
            instance.special_method
          rescue
            # May raise NotImplementedError due to safety in define_generated_method
          end
        end
      end

      context "when method matches pattern" do
        it "attempts to generate the method" do
          llm_client = instance_double(ChaosToTheRescue::LLMClient)
          allow(instance).to receive(:llm_client).and_return(llm_client)

          expect(llm_client).to receive(:generate_method_code).with(
            hash_including(method_name: :calc_sum)
          ).and_return({method_name: :calc_sum, ruby_code: "def calc_sum(*args); args.sum; end", explanation: "Sums arguments"})

          expect(ChaosToTheRescue.logger).to receive(:info).with(/Attempting to generate method/).at_least(:once)
          allow(ChaosToTheRescue.logger).to receive(:info) # Allow other info calls

          begin
            instance.calc_sum(1, 2, 3)
          rescue
            # May raise NotImplementedError due to safety in define_generated_method
          end
        end
      end

      context "when auto_define_methods is enabled" do
        before do
          ChaosToTheRescue.configure { |c| c.auto_define_methods = true }
        end

        it "defines the method on the singleton class" do
          llm_client = instance_double(ChaosToTheRescue::LLMClient)
          allow(instance).to receive(:llm_client).and_return(llm_client)

          allow(llm_client).to receive(:generate_method_code).and_return(
            {method_name: :calc_sum, ruby_code: "def calc_sum(*args); args.sum; end", explanation: "Sums"}
          )

          expect(ChaosToTheRescue.logger).to receive(:info).with(/Defined method/).at_least(:once)
          allow(ChaosToTheRescue.logger).to receive(:info) # Allow other info calls

          begin
            instance.calc_sum(1, 2)
          rescue NotImplementedError
            # Expected due to safety measures
          end

          # Method should now be defined
          expect(instance.singleton_class.instance_methods).to include(:calc_sum)
        end
      end

      context "when LLM is not available" do
        before do
          llm_client = instance_double(ChaosToTheRescue::LLMClient)
          allow(instance).to receive(:llm_client).and_return(llm_client)
          allow(llm_client).to receive(:generate_method_code).and_raise(
            ChaosToTheRescue::LLMClient::LLMNotAvailableError, "RubyLLM not available"
          )
        end

        it "raises LLMNotAvailableError" do
          expect(ChaosToTheRescue.logger).to receive(:error).with(/LLM not available/)

          expect { instance.calc_sum }.to raise_error(
            ChaosToTheRescue::LLMClient::LLMNotAvailableError
          )
        end
      end

      context "when method generation fails" do
        before do
          llm_client = instance_double(ChaosToTheRescue::LLMClient)
          allow(instance).to receive(:llm_client).and_return(llm_client)
          allow(llm_client).to receive(:generate_method_code).and_raise(
            StandardError, "Generation failed"
          )
        end

        it "logs error and raises NoMethodError" do
          expect(ChaosToTheRescue.logger).to receive(:error).with(/Failed to generate method/)

          expect { instance.calc_sum }.to raise_error(NoMethodError)
        end
      end
    end
  end

  describe "#respond_to_missing?" do
    context "when gem is disabled" do
      before do
        ChaosToTheRescue.configure { |c| c.enabled = false }
      end

      it "returns false for any method" do
        expect(instance.respond_to?(:any_method)).to be false
      end
    end

    context "when gem is enabled" do
      before do
        ChaosToTheRescue.configure do |config|
          config.enabled = true
          config.allowed_method_name_patterns = [/^calc_/]
        end
        test_class.chaos_rescue_enabled!
      end

      it "returns true for allowed methods" do
        expect(instance.respond_to?(:calc_sum)).to be true
      end

      it "returns false for non-allowed methods" do
        expect(instance.respond_to?(:not_allowed)).to be false
      end
    end
  end

  describe "#build_context_string" do
    it "includes method name" do
      context = instance.send(:build_context_string, :test_method, [], {})
      expect(context).to include("test_method")
    end

    it "includes args when present" do
      context = instance.send(:build_context_string, :test_method, [1, 2, 3], {})
      expect(context).to include("[1, 2, 3]")
    end

    it "includes kwargs when present" do
      context = instance.send(:build_context_string, :test_method, [], {key: "value"})
      expect(context).to include("key")
      expect(context).to include("value")
    end
  end
end
