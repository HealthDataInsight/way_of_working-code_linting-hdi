# frozen_string_literal: true

require 'test_helper'

module WayOfWorking
  module CodeLinting
    class HdiTest < Minitest::Test
      def test_that_it_has_a_version_number
        refute_nil ::WayOfWorking::CodeLinting::Hdi::VERSION
      end

      # Every way_of_working command requires the plugin, so keep heavy libraries lazy
      def test_requiring_the_plugin_does_not_load_octokit_or_nokogiri
        script = 'require "way_of_working/code_linting/hdi"; puts $LOADED_FEATURES.grep(%r{/(octokit|nokogiri)/})'
        output = IO.popen([RbConfig.ruby, '-Ilib', '-e', script], chdir: Hdi.root.to_s, &:read)

        assert_empty output
      end
    end
  end
end
