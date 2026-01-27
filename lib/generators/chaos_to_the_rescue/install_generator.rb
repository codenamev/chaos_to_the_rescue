# frozen_string_literal: true

require "rails/generators"

module ChaosToTheRescue
  module Generators
    # Rails generator for installing ChaosToTheRescue initializer
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      desc "Creates a ChaosToTheRescue initializer in config/initializers"

      def copy_initializer_file
        copy_file "chaos_to_the_rescue.rb", "config/initializers/chaos_to_the_rescue.rb"
      end

      def show_readme
        readme "INSTALL_README" if behavior == :invoke
      end

      private

      def readme(filename)
        say "\n" + "=" * 80
        say "ChaosToTheRescue has been installed!"
        say "=" * 80
        say "\nConfiguration file created at: config/initializers/chaos_to_the_rescue.rb"
        say "\nIMPORTANT: ChaosToTheRescue is DISABLED by default for safety."
        say "Edit the initializer to enable it and configure your preferences."
        say "\nTo use LLM features, add to your Gemfile:"
        say "  gem 'ruby_llm', '~> 0.1'"
        say "\nDocumentation: https://github.com/codenamev/chaos_to_the_rescue"
        say "=" * 80 + "\n"
      end
    end
  end
end
