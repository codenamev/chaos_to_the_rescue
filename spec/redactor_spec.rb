# frozen_string_literal: true

require "spec_helper"

RSpec.describe ChaosToTheRescue::Redactor do
  subject(:redactor) { described_class.new }

  describe "#redact" do
    it "returns empty string for nil" do
      expect(redactor.redact(nil)).to eq("")
    end

    it "returns empty string for empty string" do
      expect(redactor.redact("")).to eq("")
    end

    it "redacts ENV variable references" do
      text = 'ENV["SECRET_KEY"]'
      expect(redactor.redact(text)).to eq("[REDACTED]")
    end

    it "redacts ENV.fetch references" do
      text = 'ENV.fetch("API_KEY", "default")'
      expect(redactor.redact(text)).to eq("[REDACTED]")
    end

    it "redacts AWS access key IDs" do
      text = "AWS_ACCESS_KEY_ID=AKIAIOSFODNN7EXAMPLE"
      expect(redactor.redact(text)).to include("[REDACTED]")
    end

    it "redacts AWS secret access keys" do
      text = "AWS_SECRET_ACCESS_KEY=wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
      expect(redactor.redact(text)).to include("[REDACTED]")
    end

    it "redacts OpenAI API keys" do
      text = "sk-1234567890abcdefghijklmnopqrstuvwxyzABCDEFGHI"
      expect(redactor.redact(text)).to eq("[REDACTED]")
    end

    it "redacts GitHub personal access tokens" do
      text = "ghp_1234567890abcdefghijklmnopqrstuvwx"
      expect(redactor.redact(text)).to eq("[REDACTED]")
    end

    it "redacts Rails credentials references" do
      text = "Rails.application.credentials.secret_key_base"
      expect(redactor.redact(text)).to eq("[REDACTED]")
    end

    it "redacts generic API_KEY patterns" do
      text = 'API_KEY="supersecret123"'
      expect(redactor.redact(text)).to include("[REDACTED]")
    end

    it "redacts generic SECRET patterns" do
      text = "SECRET: my_secret_value"
      expect(redactor.redact(text)).to include("[REDACTED]")
    end

    it "redacts generic TOKEN patterns" do
      text = "TOKEN=abc123def456"
      expect(redactor.redact(text)).to include("[REDACTED]")
    end

    it "redacts generic PASSWORD patterns" do
      text = 'PASSWORD="mypassword123"'
      expect(redactor.redact(text)).to include("[REDACTED]")
    end

    it "redacts private keys" do
      text = <<~KEY
        -----BEGIN PRIVATE KEY-----
        MIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQC7
        -----END PRIVATE KEY-----
      KEY
      expect(redactor.redact(text)).to eq("[REDACTED]\n")
    end

    it "preserves non-sensitive text" do
      text = "This is a safe string with no secrets"
      expect(redactor.redact(text)).to eq(text)
    end

    it "handles multiple secrets in one string" do
      text = 'API_KEY="secret1" and TOKEN="secret2"'
      result = redactor.redact(text)
      expect(result).to include("[REDACTED]")
      expect(result).not_to include("secret1")
      expect(result).not_to include("secret2")
    end
  end

  describe "#redact_hash" do
    it "returns empty hash for nil" do
      expect(redactor.redact_hash(nil)).to eq({})
    end

    it "returns empty hash for non-hash" do
      expect(redactor.redact_hash("not a hash")).to eq({})
    end

    it "redacts string values" do
      hash = {api_key: 'API_KEY="secret123"', safe: "safe value"}
      result = redactor.redact_hash(hash)
      expect(result[:api_key]).to include("[REDACTED]")
      expect(result[:safe]).to eq("safe value")
    end

    it "recursively redacts nested hashes" do
      hash = {
        outer: {
          inner: 'SECRET="nested_secret"',
          safe: "ok"
        }
      }
      result = redactor.redact_hash(hash)
      expect(result[:outer][:inner]).to include("[REDACTED]")
      expect(result[:outer][:safe]).to eq("ok")
    end

    it "redacts arrays of strings" do
      hash = {
        list: ['API_KEY="secret"', "safe string"]
      }
      result = redactor.redact_hash(hash)
      expect(result[:list][0]).to include("[REDACTED]")
      expect(result[:list][1]).to eq("safe string")
    end

    it "preserves non-string values" do
      hash = {number: 42, bool: true, nil_val: nil}
      result = redactor.redact_hash(hash)
      expect(result[:number]).to eq(42)
      expect(result[:bool]).to be true
      expect(result[:nil_val]).to be_nil
    end
  end

  describe "#redact_array" do
    it "returns empty array for nil" do
      expect(redactor.redact_array(nil)).to eq([])
    end

    it "returns empty array for non-array" do
      expect(redactor.redact_array("not an array")).to eq([])
    end

    it "redacts string elements" do
      array = ['API_KEY="secret"', "safe string"]
      result = redactor.redact_array(array)
      expect(result[0]).to include("[REDACTED]")
      expect(result[1]).to eq("safe string")
    end

    it "recursively redacts nested arrays" do
      array = [['SECRET="inner"'], "safe"]
      result = redactor.redact_array(array)
      expect(result[0][0]).to include("[REDACTED]")
      expect(result[1]).to eq("safe")
    end

    it "redacts hash elements" do
      array = [{key: 'TOKEN="secret"'}, {safe: "ok"}]
      result = redactor.redact_array(array)
      expect(result[0][:key]).to include("[REDACTED]")
      expect(result[1][:safe]).to eq("ok")
    end
  end

  describe "#redact_object" do
    it "returns empty string for nil" do
      expect(redactor.redact_object(nil)).to eq("")
    end

    it "converts object to string and redacts" do
      obj = double(to_s: 'API_KEY="secret123"')
      expect(redactor.redact_object(obj)).to include("[REDACTED]")
    end

    it "handles objects with safe to_s" do
      obj = double(to_s: "safe object")
      expect(redactor.redact_object(obj)).to eq("safe object")
    end
  end
end
