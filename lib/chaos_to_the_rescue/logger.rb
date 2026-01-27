# frozen_string_literal: true

require "logger"

module ChaosToTheRescue
  # Logger wrapper that respects configuration settings
  class Logger
    def initialize
      @logger = ::Logger.new($stdout)
      @logger.formatter = proc do |severity, datetime, progname, msg|
        "[ChaosToTheRescue] #{severity} #{datetime.strftime("%Y-%m-%d %H:%M:%S")}: #{msg}\n"
      end
    end

    # Log a debug message
    # @param message [String] the message to log
    def debug(message)
      return unless enabled?
      ensure_level
      @logger.debug(message)
    end

    # Log an info message
    # @param message [String] the message to log
    def info(message)
      return unless enabled?
      ensure_level
      @logger.info(message)
    end

    # Log a warning message
    # @param message [String] the message to log
    def warn(message)
      return unless enabled?
      ensure_level
      @logger.warn(message)
    end

    # Log an error message
    # @param message [String] the message to log
    def error(message)
      return unless enabled?
      ensure_level
      @logger.error(message)
    end

    # Log a fatal message
    # @param message [String] the message to log
    def fatal(message)
      return unless enabled?
      ensure_level
      @logger.fatal(message)
    end

    private

    def enabled?
      ChaosToTheRescue.configuration.enabled
    end

    def ensure_level
      @logger.level = log_level_constant
    end

    def log_level_constant
      level = ChaosToTheRescue.configuration.log_level
      case level
      when :debug then ::Logger::DEBUG
      when :info then ::Logger::INFO
      when :warn then ::Logger::WARN
      when :error then ::Logger::ERROR
      when :fatal then ::Logger::FATAL
      else ::Logger::INFO
      end
    end
  end

  # Module-level logger instance
  def self.logger
    @logger ||= Logger.new
  end
end
