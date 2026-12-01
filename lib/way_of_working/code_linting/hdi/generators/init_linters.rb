# frozen_string_literal: true

require 'thor'
require 'way_of_working/paths'
require 'octokit'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # This generator initialises the linter
        class InitLinters < Thor::Group
          include Thor::Actions
          include GithubMetadata

          source_root ::WayOfWorking::CodeLinting::Hdi.source_root

          LINTING_BUILD_PHASE =
            "				2F0882F42AAB152D00DB0B2B /* ShellScript */,\n"
          LINTING_BUILD_PHASE_DETAILS = <<~CONFIG
            /* Begin PBXShellScriptBuildPhase section */
            \t\t2F0882F42AAB152D00DB0B2B /* ShellScript */ = {
            \t\t\tisa = PBXShellScriptBuildPhase;
            \t\t\tbuildActionMask = 2147483647;
            \t\t\tfiles = (
            \t\t\t);
            \t\t\tinputFileListPaths = (
            \t\t\t);
            \t\t\tinputPaths = (
            \t\t\t);
            \t\t\toutputFileListPaths = (
            \t\t\t);
            \t\t\toutputPaths = (
            \t\t\t);
            \t\t\trunOnlyForDeploymentPostprocessing = 0;
            \t\t\tshellPath = /bin/sh;
            \t\t\tshellScript = "if [[ \\"$(uname -m)\\" == arm64 ]]; then\\n    export PATH=\\"/opt/homebrew/bin:$PATH\\"\\nfi\\n\\nif which swiftlint > /dev/null; then\\n  swiftlint\\nelse\\n  echo \\"warning: SwiftLint not installed, download from https://github.com/realm/SwiftLint\\"\\nfi\\n";
            \t\t};
            /* End PBXShellScriptBuildPhase section */

          CONFIG

          # Only for repos with JavaScript: without a package-lock.json, `npm ci` would fail the run
          MEGALINTER_ESLINT_CONFIG = <<~CONFIG
            # Run the project's own eslint and eslint.config.js (the same as `npx eslint`).
            # MegaLinter's bundled eslint can't resolve the config's plugins (neostandard etc.).
            JAVASCRIPT_ES_PRE_COMMANDS:
              - command: npm ci --ignore-scripts --no-audit --no-fund
                cwd: workspace
                continue_if_failed: false
            JAVASCRIPT_ES_CLI_EXECUTABLE: node_modules/.bin/eslint

          CONFIG

          def give_code_standards_team_rw_access_to_repo
            return unless github_organisation && github_full_repo_name

            client = octokit_client

            say "Adding #{code_standards_team} team with write access to #{github_full_repo_name}..."

            client.add_team_repository(
              "#{github_organisation}/#{code_standards_team}",
              github_full_repo_name,
              permission: 'push'
            )

            say "Successfully granted write access to #{code_standards_team} team", :green
          rescue Octokit::Error => e
            say "Warning: Could not add team to repository: #{e.message}", :yellow
            say 'You may need to configure this manually or ensure you have proper GitHub permissions', :yellow
          end

          def protect_github_linters_directory
            protect_files_in_codeowners '/.github/linters/'
          end

          def copy_github_linters_rubocop_config_file
            copy_file '.github/linters/rubocop_defaults.yml'
          end

          def remove_github_linters_markdown_link_check_config_file
            # MegaLinter no longer ships markdown-link-check
            remove_file '.github/linters/.markdown-link-check.json'
          end

          def configure_markdownlint
            # We don't have these files in the repo, but we want to protect them in CODEOWNERS
            protect_files_in_codeowners '.markdownlintignore', '.markdownlint.*'

            prepend_to_file_if_exists 'CHANGELOG.md', "<!-- markdownlint-disable-file MD024 -->\n"
          end

          def configure_eslint
            if javascript_files_present?
              # ESLint 9+ (as bundled with MegaLinter) only reads flat config
              remove_file '.eslintrc.js'
              remove_file '.eslintignore'
              protect_and_copy_file 'eslint.config.js'

              run 'npm install --save-dev ' \
                  'eslint@^10.14.0 ' \
                  'eslint-plugin-cypress@^7.0.4 ' \
                  'globals@^17.14.0 ' \
                  'neostandard@^0.14.1'
              run 'npm pkg set scripts.lint="eslint ." scripts.lint:fix="eslint . --fix"'
            else
              say 'No JavaScript files found, skipping ESLint configuration'
            end
          end

          def copy_megalinter_github_workflow_action
            protect_and_copy_file '.github/workflows/mega-linter.yml'
          end

          def copy_megalinter_dot_file
            protect_and_copy_file '.mega-linter.yml'
            return unless javascript_files_present?

            inject_into_file '.mega-linter.yml', MEGALINTER_ESLINT_CONFIG, before: 'SHOW_ELAPSED_TIME:'
          end

          def create_gitignore_if_missing
            create_file_if_missing '.gitignore'
          end

          def gitignore_reports_folder
            append_to_file '.gitignore', "megalinter-reports/\n"
          end

          def gitignore_rubocop_cached_file
            append_to_file '.gitignore', ".rubocop-https---*\n"
          end

          def copy_yamllint_config_file
            protect_and_copy_file '.yamllint.yml'
          end

          def copy_rubocop_options_file
            protect_and_copy_file '.rubocop'
          end

          def inject_swiftlint_into_xcode_project_build_process
            return unless xcode_project_file && File.exist?(xcode_project_file)

            inject_into_file xcode_project_file,
                             LINTING_BUILD_PHASE,
                             after: "buildPhases = (\n"

            inject_into_file xcode_project_file,
                             LINTING_BUILD_PHASE_DETAILS,
                             after: "/* End PBXResourcesBuildPhase section */\n\n"
          end

          private

          def octokit_client
            @octokit_client ||= begin
              # Try to use GITHUB_TOKEN environment variable, or let Octokit use netrc
              token = ENV.fetch('GITHUB_TOKEN', nil)
              Octokit::Client.new(access_token: token)
            end
          end

          def prepend_to_file_if_exists(file, content)
            file_path = File.join(destination_root, file)

            prepend_to_file file, content if File.exist?(file_path)
          end

          def protect_and_copy_file(file)
            protect_files_in_codeowners(file)
            copy_file(file)
          end

          def javascript_files_present?
            Dir.glob(File.join(destination_root, '**/*.{js,jsx,mjs,cjs}')).
              reject { |file| file.end_with?('eslint.config.js') }.
              reject { |file| file.include?('/megalinter-reports/') }.
              any?
          end

          def xcode_project_file
            Dir.glob(File.join(destination_root, '*.xcodeproj/project.pbxproj')).first
          end

          def create_file_if_missing(path)
            path = File.join(destination_root, path)
            return if behavior == :revoke || File.exist?(path)

            File.open(path, 'w', &:write)
          end

          def codeowners_file_path
            ['.github/CODEOWNERS', 'CODEOWNERS', 'docs/CODEOWNERS'].each do |path|
              full_path = File.join(destination_root, path)
              return full_path if File.exist?(full_path)
            end
            File.join(destination_root, '.github/CODEOWNERS')
          end

          def protect_files_in_codeowners(*files)
            return unless github_organisation

            codeowners_path = codeowners_file_path
            create_file(codeowners_path) unless File.exist?(codeowners_path)

            owner = "@#{github_organisation}/#{code_standards_team}"

            files.each do |file|
              append_to_file codeowners_path, "#{file} #{owner}\n"
            end
          end
        end
      end
    end
  end
end
