# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator do
  describe ".configure" do
    it "yields the configuration object for modification" do
      original_config = described_class.configuration

      described_class.configure do |config|
        expect(config).to be_a(SquareSandboxSimulator::Configuration)
        config.tax_rate = 10.0
      end

      expect(described_class.configuration.tax_rate).to eq(10.0)

      # Restore original
      described_class.configuration = original_config
    end
  end

  describe "eager loading" do
    it "always eager loads (unconditional)" do
      # The loader calls eager_load unconditionally at require time.
      # Verify the gem module and its autoloaded constants are defined.
      expect(defined?(SquareSandboxSimulator::Configuration)).to be_truthy
      expect(defined?(SquareSandboxSimulator::Database)).to be_truthy
    end
  end
end
