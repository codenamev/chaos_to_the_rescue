# frozen_string_literal: true

require_relative "lib/chaos_to_the_rescue/version"

Gem::Specification.new do |spec|
  spec.name = "chaos_to_the_rescue"
  spec.version = ChaosToTheRescue::VERSION
  spec.authors = ["Valentino Stoll"]
  spec.email = ["v@codenamev.com"]

  spec.summary = "Safe-by-default LLM-powered method generation and Rails error rescue suggestions"
  spec.description = "ChaosToTheRescue uses LLMs to generate missing methods on-the-fly and suggest fixes for Rails exceptions. Features comprehensive security (secret redaction, opt-in behavior, no auto-execution) and is disabled by default for production safety."
  spec.homepage = "https://github.com/codenamev/chaos_to_the_rescue"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["allowed_push_host"] = "https://rubygems.org"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/codenamev/chaos_to_the_rescue"
  spec.metadata["changelog_uri"] = "https://github.com/codenamev/chaos_to_the_rescue/blob/main/CHANGELOG.md"

  # Specify which files should be added to the gem when it is released.
  # The `git ls-files -z` loads the files in the RubyGem that have been added into git.
  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ Gemfile .gitignore .rspec spec/ .github/ .standard.yml])
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # Core dependencies
  spec.add_dependency "logger", "~> 1.6"

  # Optional dependency for LLM integration
  # Users need to add ruby_llm to their Gemfile to enable LLM features
  # spec.add_dependency "ruby_llm", "~> 0.1"
end
