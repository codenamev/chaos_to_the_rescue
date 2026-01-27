# frozen_string_literal: true

require "spec_helper"

RSpec.describe ChaosToTheRescue::Configuration do
  subject(:config) { described_class.new }

  describe "defaults" do
    it "is disabled by default" do
      expect(config.enabled).to be false
    end

    it "has auto_define_methods disabled by default" do
      expect(config.auto_define_methods).to be false
    end

    it "has empty allowed_method_name_patterns by default" do
      expect(config.allowed_method_name_patterns).to eq([])
    end

    it "has empty allowlist by default" do
      expect(config.allowlist).to eq([])
    end

    it "uses gpt-5-mini as default model" do
      expect(config.model).to eq("gpt-5-mini")
    end

    it "has default max_prompt_chars of 8000" do
      expect(config.max_prompt_chars).to eq(8000)
    end

    it "has info log level by default" do
      expect(config.log_level).to eq(:info)
    end

    it "has log_suggestions enabled by default" do
      expect(config.log_suggestions).to be true
    end

    it "has default suggestions_log_path" do
      expect(config.suggestions_log_path).to eq("tmp/chaos_to_the_rescue_suggestions.log")
    end

    it "has default redaction patterns" do
      expect(config.redact_patterns).to be_an(Array)
      expect(config.redact_patterns).not_to be_empty
    end
  end

  describe "#configure" do
    it "allows configuration via block" do
      config.configure do |c|
        c.enabled = true
        c.model = "gpt-4"
      end

      expect(config.enabled).to be true
      expect(config.model).to eq("gpt-4")
    end

    it "is thread-safe" do
      threads = 10.times.map do |i|
        Thread.new do
          config.configure do |c|
            c.max_prompt_chars = 1000 + i
          end
        end
      end

      threads.each(&:join)
      expect(config.max_prompt_chars).to be_between(1000, 1009)
    end
  end

  describe "#allow_everything!" do
    it "sets allowed_method_name_patterns to match all" do
      config.allow_everything!
      expect(config.allowed_method_name_patterns).to eq([/.*/])
    end

    it "allows any method name after calling" do
      config.allow_everything!
      expect(config.method_allowed?(:any_method)).to be true
      expect(config.method_allowed?(:another_method)).to be true
      expect(config.method_allowed?("string_method")).to be true
    end

    it "replaces existing patterns" do
      config.allowed_method_name_patterns = [/^calc_/]
      config.allow_everything!
      expect(config.allowed_method_name_patterns).to eq([/.*/])
      expect(config.method_allowed?(:not_calc_method)).to be true
    end

    it "is thread-safe" do
      threads = 10.times.map do
        Thread.new { config.allow_everything! }
      end
      threads.each(&:join)
      expect(config.allowed_method_name_patterns).to eq([/.*/])
    end
  end

  describe "#method_allowed?" do
    context "with empty allowlist and patterns" do
      it "returns false for any method" do
        expect(config.method_allowed?(:any_method)).to be false
      end
    end

    context "with allowlist" do
      before do
        config.allowlist = [:allowed_method, "another_allowed"]
      end

      it "returns true for allowlisted symbols" do
        expect(config.method_allowed?(:allowed_method)).to be true
      end

      it "returns true for allowlisted strings as symbols" do
        expect(config.method_allowed?(:another_allowed)).to be true
      end

      it "returns true for allowlisted strings" do
        expect(config.method_allowed?("allowed_method")).to be true
      end

      it "returns false for non-allowlisted methods" do
        expect(config.method_allowed?(:not_allowed)).to be false
      end
    end

    context "with patterns" do
      before do
        config.allowed_method_name_patterns = [/^calc_/, /^compute_\w+$/]
      end

      it "returns true for methods matching patterns" do
        expect(config.method_allowed?(:calc_sum)).to be true
        expect(config.method_allowed?("calc_average")).to be true
        expect(config.method_allowed?(:compute_total)).to be true
      end

      it "returns false for methods not matching patterns" do
        expect(config.method_allowed?(:other_method)).to be false
        expect(config.method_allowed?("compute_")).to be false
      end
    end

    context "with both allowlist and patterns" do
      before do
        config.allowlist = [:special_method]
        config.allowed_method_name_patterns = [/^calc_/]
      end

      it "returns true if in allowlist" do
        expect(config.method_allowed?(:special_method)).to be true
      end

      it "returns true if matches pattern" do
        expect(config.method_allowed?(:calc_sum)).to be true
      end

      it "returns false if neither" do
        expect(config.method_allowed?(:other_method)).to be false
      end
    end
  end

  describe "#reset!" do
    it "resets configuration to defaults" do
      config.configure do |c|
        c.enabled = true
        c.model = "custom-model"
        c.allowlist = [:test]
      end

      config.reset!

      expect(config.enabled).to be false
      expect(config.model).to eq("gpt-5-mini")
      expect(config.allowlist).to eq([])
    end
  end
end
