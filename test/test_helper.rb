# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

require 'active_support'
require 'rails/generators/test_case'
require 'way_of_working/code_linting/hdi'

require 'active_support/testing/autorun'

ActiveSupport.test_order = :random if ActiveSupport.respond_to?(:test_order=)

require 'mocha/minitest'

# Keeps generator tests off the network: they read a saved copy of the MegaLinter supported linters page,
# and the destination is its own git repo, so it doesn't pick up this clone's GitHub remote
module OfflineGeneratorTest
  def setup
    super
    system('git', 'init', '-q', destination_root.to_s, exception: true)
    WayOfWorking::CodeLinting::Hdi::Generators::DocumentLinters.any_instance.stubs(:supported_linters_html).
      returns(File.read(File.expand_path('resources/supported-linters.html', __dir__)))
  end
end
Rails::Generators::TestCase.prepend(OfflineGeneratorTest)
