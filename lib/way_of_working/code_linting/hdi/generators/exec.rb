# frozen_string_literal: true

require 'thor'
require 'rainbow'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # This generator runs the linter
        class Exec < Thor::Group
          argument :path, type: :string, required: false, desc: 'Optional path of the file to lint'

          # Pinned so each run executes a known release; bump deliberately
          MEGA_LINTER_RUNNER = 'mega-linter-runner@10.2.0'

          desc 'This runs the linter on this project'

          def run_first
            @start_time = Time.now

            say(Rainbow("Limiting linters to #{path}\n").yellow) if path
          end

          # Run RuboCop
          def prep_and_run_rubocop
            say(Rainbow('Running RuboCop...').yellow)

            @rubocop_ok = run_rubocop(ARGV[2..])
          end

          # Run MegaLinter
          def prep_and_run_megalinter
            command = ['npx', MEGA_LINTER_RUNNER, '--remove-container']
            # Configure MegaLinter to only lint a specific file or folder, if defined
            command.prepend("MEGALINTER_FILES_TO_LINT=\"#{path}\"") if path
            # We only want reports created in the working directory
            command.prepend('env', "GITHUB_WORKSPACE=\"#{Dir.pwd}\"")

            say(Rainbow("\nRunning MegaLinter...").yellow)

            @megalinter_ok = run_megalinter(command)
          end

          # We run this last to enable all the linters to run first
          def run_last
            say(Rainbow("\nTotal time taken: #{(Time.now - @start_time).to_i} seconds").yellow)

            if !@rubocop_ok || !@megalinter_ok
              abort(Rainbow("\nLinter failed!").red) # rubocop:disable Rails/Exit -- Thor CLI, not a Rails app
            else
              say(Rainbow("\nLinter Succeeded!").green)
            end
          end

          private

          def path_directory
            return path if File.directory?(path)

            File.dirname(path)
          end

          def run_rubocop(arguments) # rubocop:disable Naming/PredicateMethod -- runs RuboCop, returns success
            # We lazy-load RuboCop so that the task doesn't dramatically impact the
            # load time of our commands.
            require 'rubocop'

            cli = RuboCop::CLI.new
            !cli.run(arguments).nonzero?
          end

          def run_megalinter(arguments)
            arguments.prepend('time')

            system(*arguments)
          end
        end
      end
    end
  end
end
