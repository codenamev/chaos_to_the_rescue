# frozen_string_literal: true

RSpec.describe ChaosToTheRescue do
  before do
    described_class.reset_configuration!
  end

  it "has a version number" do
    expect(ChaosToTheRescue::VERSION).not_to be nil
  end

  describe ".configuration" do
    it "returns a Configuration instance" do
      expect(described_class.configuration).to be_a(ChaosToTheRescue::Configuration)
    end

    it "returns the same instance on multiple calls" do
      config1 = described_class.configuration
      config2 = described_class.configuration
      expect(config1).to be(config2)
    end
  end

  describe ".configure" do
    it "yields the configuration object" do
      expect { |b| described_class.configure(&b) }.to yield_with_args(ChaosToTheRescue::Configuration)
    end

    it "allows setting configuration options" do
      described_class.configure do |config|
        config.enabled = true
        config.model = "gpt-4"
      end

      expect(described_class.configuration.enabled).to be true
      expect(described_class.configuration.model).to eq("gpt-4")
    end
  end

  describe ".reset_configuration!" do
    it "resets configuration to defaults" do
      described_class.configure do |config|
        config.enabled = true
        config.model = "custom"
      end

      described_class.reset_configuration!

      expect(described_class.configuration.enabled).to be false
      expect(described_class.configuration.model).to eq("gpt-5-mini")
    end
  end

  describe ".logger" do
    it "returns a Logger instance" do
      expect(described_class.logger).to be_a(ChaosToTheRescue::Logger)
    end

    it "returns the same instance on multiple calls" do
      logger1 = described_class.logger
      logger2 = described_class.logger
      expect(logger1).to be(logger2)
    end
  end

  describe "integration" do
    it "has all required components loaded" do
      expect(defined?(ChaosToTheRescue::Configuration)).to be_truthy
      expect(defined?(ChaosToTheRescue::Redactor)).to be_truthy
      expect(defined?(ChaosToTheRescue::Logger)).to be_truthy
      expect(defined?(ChaosToTheRescue::LLMClient)).to be_truthy
      expect(defined?(ChaosToTheRescue::ChaosRescue)).to be_truthy
    end

    it "is disabled by default for safety" do
      expect(described_class.configuration.enabled).to be false
    end

    it "does not auto-define methods by default for safety" do
      expect(described_class.configuration.auto_define_methods).to be false
    end
  end
end
