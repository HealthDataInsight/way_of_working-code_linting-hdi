# frozen_string_literal: true

require 'test_helper'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # This class tests the Linter::Exec Thor Group (generator)
        class ExecTest < Rails::Generators::TestCase
          tests WayOfWorking::CodeLinting::Hdi::Generators::Exec
          destination WayOfWorking::CodeLinting::Hdi.root.join('tmp/generators')

          test 'generator runs without errors' do
            generator_class.any_instance.stubs(:run_rubocop).returns(true)
            generator_class.any_instance.stubs(:run_megalinter).returns(true)

            assert_nothing_raised do
              run_generator
            end
          end

          test 'rubocop is given the path argument, or nothing when there is none' do
            generator_class.any_instance.stubs(:run_megalinter).returns(true)
            # run_generator appends Rails options that would be taken as the path, so start the generator directly
            start = ->(args) { capture(:stdout) { generator_class.start(args, destination_root:) } }

            generator_class.any_instance.expects(:run_rubocop).with([]).returns(true)
            assert_nothing_raised { start.call([]) }

            generator_class.any_instance.expects(:run_rubocop).with(['lib/foo.rb']).returns(true)
            assert_nothing_raised { start.call(%w[lib/foo.rb]) }
          end

          test 'megalinter runner is pinned to an exact version' do
            generator_class.any_instance.stubs(:run_rubocop).returns(true)
            generator_class.any_instance.expects(:run_megalinter).
              with { |command| command.include?(Exec::MEGA_LINTER_RUNNER) }.returns(true)

            run_generator

            assert_match(/\Amega-linter-runner@\d+\.\d+\.\d+\z/, Exec::MEGA_LINTER_RUNNER)
          end

          test 'generator aborts if linters error' do
            Rainbow.enabled = false

            # MegaLinter errors
            generator_class.any_instance.stubs(:run_megalinter).returns(false)
            generator_class.any_instance.stubs(:run_rubocop).returns(true)

            stderr = capture(:stderr) do
              assert_raise ::SystemExit do
                run_generator
              end
            end
            assert_equal 'Linter failed!', stderr.strip

            # Rubocop errors
            generator_class.any_instance.stubs(:run_megalinter).returns(true)
            generator_class.any_instance.stubs(:run_rubocop).returns(false)

            stderr = capture(:stderr) do
              assert_raise ::SystemExit do
                run_generator
              end
            end
            assert_equal 'Linter failed!', stderr.strip

            # MegaLinter and Rubocop errors
            generator_class.any_instance.stubs(:run_megalinter).returns(false)
            generator_class.any_instance.stubs(:run_rubocop).returns(false)

            stderr = capture(:stderr) do
              assert_raise ::SystemExit do
                run_generator
              end
            end
            assert_equal 'Linter failed!', stderr.strip
          end
        end
      end
    end
  end
end
