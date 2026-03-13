# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "square_sandbox_simulator"
  spec.version = "0.1.0"
  spec.authors = ["Dan"]
  spec.email = ["dan@theownerstack.com"]
  spec.summary = "Square POS sandbox data simulator"
  spec.description = "Generates realistic POS data (orders, payments, categories, items) in Square sandbox for testing"
  spec.homepage = "https://github.com/dan1d/square_sandbox_simulator"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0.0"
  spec.files = Dir["lib/**/*", "bin/*", "LICENSE.txt", "README.md"]
  spec.bindir = "bin"
  spec.executables = ["simulate"]

  spec.add_dependency "activerecord", "~> 8.0"
  spec.add_dependency "concurrent-ruby", "~> 1.2"
  spec.add_dependency "dotenv", "~> 3.0"
  spec.add_dependency "factory_bot", "~> 6.4"
  spec.add_dependency "faker", "~> 3.2"
  spec.add_dependency "pg", "~> 1.5"
  spec.add_dependency "rest-client", "~> 2.1"
  spec.add_dependency "thor", "~> 1.3"
  spec.add_dependency "tzinfo", "~> 2.0"
  spec.add_dependency "zeitwerk", "~> 2.6"

  spec.add_development_dependency "database_cleaner-active_record", "~> 2.1"
  spec.add_development_dependency "rspec", "~> 3.12"
  spec.add_development_dependency "rubocop", "~> 1.50"
  spec.add_development_dependency "rubocop-rspec", "~> 3.0"
  spec.add_development_dependency "simplecov", "~> 0.22"
  spec.add_development_dependency "vcr", "~> 6.1"
  spec.add_development_dependency "webmock", "~> 3.18"
  spec.metadata["rubygems_mfa_required"] = "true"
end
