# frozen_string_literal: true

require 'thor'
require 'way_of_working/paths'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # This generator initialises the linter
        class InitLinters < Thor::Group
          include Thor::Actions
          include GithubMetadata
          include XcodeBuildPhase

          source_root ::WayOfWorking::CodeLinting::Hdi.source_root

          # Only for repos with JavaScript: without a package-lock.json, `npm ci` would fail the run
          MEGALINTER_ESLINT_CONFIG = <<~CONFIG
            # Run the project's own eslint and eslint.config.js (the same as `npx eslint`).
            # MegaLinter's bundled eslint can't resolve the config's plugins (neostandard etc.).
            JAVASCRIPT_ES_PRE_COMMANDS:
              - command: npm ci --include=dev --ignore-scripts --no-audit --no-fund
                cwd: workspace
                continue_if_failed: false
            JAVASCRIPT_ES_CLI_EXECUTABLE: node_modules/.bin/eslint

          CONFIG

          NPM_INSTALL_ESLINT = 'npm install --save-dev --save-exact --ignore-scripts --no-audit --no-fund ' \
                               'eslint@10.14.0 ' \
                               'eslint-plugin-cypress@7.0.4 ' \
                               'globals@17.14.0 ' \
                               'neostandard@0.14.1'

          # Dependencies, plus the folders the eslint.config.js template ignores, aren't the project's own JavaScript
          NON_PROJECT_JAVASCRIPT = %r{(\A|/)node_modules/|\A(coverage|megalinter-reports|public|vendor)/}

          MISSING_GITHUB_TOKEN_MESSAGE = 'Skipping granting code-standards-team write access: set GITHUB_TOKEN ' \
                                         'to a token that can manage the repository, or grant access manually'

          def give_code_standards_team_rw_access_to_repo
            return unless github_organisation && github_full_repo_name

            return say(MISSING_GITHUB_TOKEN_MESSAGE, :yellow) unless ENV['GITHUB_TOKEN']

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

              # Exact versions, no install scripts, and no GitHub token in the npm environment
              run NPM_INSTALL_ESLINT, env: { 'GITHUB_TOKEN' => nil }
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
            append_line_to_file '.gitignore', 'megalinter-reports/'
          end

          def gitignore_rubocop_cached_file
            append_line_to_file '.gitignore', '.rubocop-https---*'
          end

          def copy_yamllint_config_file
            protect_and_copy_file '.yamllint.yml'
          end

          def copy_rubocop_options_file
            protect_and_copy_file '.rubocop'
          end

          def inject_swiftlint_into_xcode_project_build_process
            return unless xcode_project_file && File.exist?(xcode_project_file)

            content = File.read(xcode_project_file)
            build_phases_anchor = xcode_main_target_build_phases_anchor(content)
            # Check both anchors first, so we never leave a reference to an undefined build phase
            unless build_phases_anchor && content.include?(LINTING_BUILD_PHASE_DETAILS_ANCHOR)
              say 'Could not find the main target and sources build phase in the Xcode project, ' \
                  'skipping SwiftLint build phase'
              return
            end

            inject_into_file xcode_project_file, LINTING_BUILD_PHASE, after: build_phases_anchor
            inject_into_file xcode_project_file, LINTING_BUILD_PHASE_DETAILS, before: LINTING_BUILD_PHASE_DETAILS_ANCHOR
          end

          private

          def octokit_client
            @octokit_client ||= begin
              # Lazy-loaded so requiring the plugin doesn't slow every command
              require 'octokit'

              Octokit::Client.new(access_token: ENV.fetch('GITHUB_TOKEN'))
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
            Dir.glob('**/*.{js,jsx,mjs,cjs}', base: destination_root).
              reject { |file| file == 'eslint.config.js' }.
              grep_v(NON_PROJECT_JAVASCRIPT).
              any?
          end

          def xcode_project_file
            Dir.glob(File.join(destination_root, '*.xcodeproj/project.pbxproj')).first
          end

          # Matches the buildPhases list of the project's first target only (usually the app),
          # so the single build phase object isn't shared by every target
          def xcode_main_target_build_phases_anchor(content)
            uuid = content[/^\t\t\ttargets = \(\n\t\t\t\t(\h{24}) /, 1]
            return unless uuid

            anchor = %r{^\t\t#{uuid} /\* [^\n]* \*/ = \{\n(?:\t\t\t[^\n]*\n)*?\t\t\tbuildPhases = \(\n}
            anchor if content.match?(anchor)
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
              append_line_to_file codeowners_path, "#{file} #{owner}"
            end
          end

          # Starts a new line if the file doesn't end with one, so the entry isn't merged into the last line
          def append_line_to_file(path, line)
            full_path = File.expand_path(path, destination_root)
            content = File.exist?(full_path) ? File.read(full_path) : ''
            separator = behavior == :revoke || content.empty? || content.end_with?("\n") ? '' : "\n"

            append_to_file path, "#{separator}#{line}\n"
          end
        end
      end
    end
  end
end
