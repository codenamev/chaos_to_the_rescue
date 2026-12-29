# frozen_string_literal: true

source "https://rubygems.org"

# Specify your gem's dependencies in chaos_to_the_rescue.gemspec
gemspec

gem "irb"
gem "rake", "~> 13.0"

gem "rspec", "~> 3.0"
gem "ruby_llm"

gem "standard", "~> 1.3"

# Checks Gemfile.lock for known vulnerabilities; CI runs it.
gem "bundler-audit", "~> 0.9", require: false

# Ruby bundles an older psych. Without this line nothing locks it, so the old
# one loads and the audit can't see it.
gem "psych", ">= 5.5.4", require: false
