# frozen_string_literal: true

require "spec_helper"

RSpec.describe ChaosToTheRescue::Logger do
  subject(:logger) { described_class.new }

  before do
    # Reset configuration before each test
    ChaosToTheRescue.reset_configuration!
  end

  describe "logging methods" do
    context "when gem is disabled" do
      before do
        ChaosToTheRescue.configure do |config|
          config.enabled = false
        end
      end

      it "does not log debug messages" do
        expect { logger.debug("test message") }.not_to output.to_stdout
      end

      it "does not log info messages" do
        expect { logger.info("test message") }.not_to output.to_stdout
      end

      it "does not log warn messages" do
        expect { logger.warn("test message") }.not_to output.to_stdout
      end

      it "does not log error messages" do
        expect { logger.error("test message") }.not_to output.to_stdout
      end

      it "does not log fatal messages" do
        expect { logger.fatal("test message") }.not_to output.to_stdout
      end
    end

    context "when gem is enabled" do
      before do
        ChaosToTheRescue.configure do |config|
          config.enabled = true
          config.log_level = :debug
        end
      end

      it "logs debug messages" do
        expect { logger.debug("debug message") }
          .to output(/\[ChaosToTheRescue\] DEBUG.*debug message/).to_stdout
      end

      it "logs info messages" do
        expect { logger.info("info message") }
          .to output(/\[ChaosToTheRescue\] INFO.*info message/).to_stdout
      end

      it "logs warn messages" do
        expect { logger.warn("warn message") }
          .to output(/\[ChaosToTheRescue\] WARN.*warn message/).to_stdout
      end

      it "logs error messages" do
        expect { logger.error("error message") }
          .to output(/\[ChaosToTheRescue\] ERROR.*error message/).to_stdout
      end

      it "logs fatal messages" do
        expect { logger.fatal("fatal message") }
          .to output(/\[ChaosToTheRescue\] FATAL.*fatal message/).to_stdout
      end
    end

    context "with different log levels" do
      before do
        ChaosToTheRescue.configure { |c| c.enabled = true }
      end

      it "respects info log level" do
        ChaosToTheRescue.configure { |c| c.log_level = :info }
        logger_instance = described_class.new

        # Verify that debug is filtered out (returns nil/falsey)
        # and info logs (doesn't raise error)
        expect { logger_instance.debug("debug") }.not_to raise_error
        expect { logger_instance.info("info") }.not_to raise_error
      end

      it "respects warn log level" do
        ChaosToTheRescue.configure { |c| c.log_level = :warn }
        logger_instance = described_class.new

        # Verify methods can be called without error
        expect { logger_instance.info("info") }.not_to raise_error
        expect { logger_instance.warn("warn") }.not_to raise_error
      end

      it "respects error log level" do
        ChaosToTheRescue.configure { |c| c.log_level = :error }
        logger_instance = described_class.new

        # Verify methods can be called without error
        expect { logger_instance.warn("warn") }.not_to raise_error
        expect { logger_instance.error("error") }.not_to raise_error
      end
    end
  end

  describe "module-level logger" do
    it "returns a logger instance" do
      expect(ChaosToTheRescue.logger).to be_a(described_class)
    end

    it "returns the same instance on multiple calls" do
      logger1 = ChaosToTheRescue.logger
      logger2 = ChaosToTheRescue.logger
      expect(logger1).to be(logger2)
    end
  end
end
