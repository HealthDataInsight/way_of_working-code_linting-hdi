require 'test_helper'
require 'octokit'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # This class tests the Linter::Init Thor Group (generator)
        class InitLintersTest < Rails::Generators::TestCase
          tests WayOfWorking::CodeLinting::Hdi::Generators::Init
          destination WayOfWorking::CodeLinting::Hdi.root.join('tmp/generators')
          setup :prepare_destination

          test 'generator runs without errors' do
            assert_nothing_raised do
              run_generator
            end
          end

          test 'files are created and revoked' do
            run_generator

            assert_file '.github/linters/rubocop_defaults.yml'
            assert_file '.github/workflows/mega-linter.yml' do |content|
              # MegaLinter runs PR-controlled code, so no stored token and no write access
              assert_match('persist-credentials: false', content)
              refute_match(/^\s*token:/, content)
              refute_match('contents: write', content)
              # Lint every PR commit, and the whole codebase on main
              assert_match(/^      - synchronize$/, content)
              assert_match(/^  push:\n    branches:\n      - main$/, content)
              # Third-party actions are pinned to a commit SHA
              content.scan(/^\s*#?\s*uses: (\S+)/).flatten.each { |action| assert_match(/@\h{40}\z/, action) }
            end
            assert_file '.mega-linter.yml' do |content|
              refute_match('JAVASCRIPT_ES_PRE_COMMANDS', content)
            end
            assert_file '.rubocop'
            assert_file '.yamllint.yml'

            assert_file '.gitignore' do |content|
              assert_match("megalinter-reports/\n", content)
              assert_match(".rubocop-https---*\n", content)
            end

            run_generator [], behavior: :revoke

            assert_no_file '.github/linters/rubocop_defaults.yml'
            assert_no_file '.github/workflows/mega-linter.yml'
            assert_no_file '.mega-linter.yml'
            assert_no_file '.rubocop'
            assert_no_file '.yamllint.yml'

            assert_file '.gitignore' do |content|
              refute_match("megalinter-reports/\n", content)
              refute_match(".rubocop-https---*\n", content)
            end
          end

          test 'legacy markdown-link-check config is removed' do
            FileUtils.mkdir_p(destination_root.join('.github/linters'))
            File.write(destination_root.join('.github/linters/.markdown-link-check.json'), '{}')

            run_generator

            assert_no_file '.github/linters/.markdown-link-check.json'
          end

          test 'javascript projects get a flat eslint config' do
            File.write(destination_root.join('app.js'), '')
            File.write(destination_root.join('.eslintrc.js'), '')
            File.write(destination_root.join('.eslintignore'), '')
            InitLinters.any_instance.expects(:run).with(InitLinters::NPM_INSTALL_ESLINT, env: { 'GITHUB_TOKEN' => nil })
            InitLinters.any_instance.expects(:run).
              with('npm pkg set scripts.lint="eslint ." scripts.lint:fix="eslint . --fix"')

            run_generator

            assert_file 'eslint.config.js'
            assert_no_file '.eslintrc.js'
            assert_no_file '.eslintignore'
            assert_file '.mega-linter.yml' do |content|
              assert_match('JAVASCRIPT_ES_PRE_COMMANDS', content)
            end
          end

          test 'vendored and dependency javascript does not trigger eslint setup' do
            %w[node_modules/pkg public/assets vendor/js coverage megalinter-reports app/node_modules/x].each do |dir|
              FileUtils.mkdir_p(destination_root.join(dir))
              File.write(destination_root.join(dir, 'lib.js'), '')
            end
            InitLinters.any_instance.expects(:run).never

            run_generator

            assert_no_file 'eslint.config.js'
            assert_file '.mega-linter.yml' do |content|
              refute_match('JAVASCRIPT_ES_PRE_COMMANDS', content)
            end
          end

          test 'codeowners entries start on a new line and are not duplicated' do
            InitLinters.any_instance.stubs(:github_organisation).returns('org')
            FileUtils.mkdir_p(destination_root.join('.github'))
            File.write(destination_root.join('.github/CODEOWNERS'), '*.rb @org/ruby-team')
            File.write(destination_root.join('.gitignore'), 'tmp/')

            2.times { run_generator }

            assert_file '.github/CODEOWNERS' do |content|
              assert content.start_with?("*.rb @org/ruby-team\n/.github/linters/ @org/code-standards-team\n")
              assert_equal 1, content.scan('/.github/linters/ @org/code-standards-team').size
            end
            assert_file '.gitignore', "tmp/\nmegalinter-reports/\n.rubocop-https---*\n"
          end

          test 'team access is skipped without a github token' do
            InitLinters.any_instance.stubs(:github_organisation).returns('org')
            InitLinters.any_instance.stubs(:github_full_repo_name).returns('org/app')
            InitLinters.any_instance.expects(:octokit_client).never

            output = with_github_token(nil) { run_generator }

            assert_match 'set GITHUB_TOKEN', output
          end

          test 'team access is granted with a github token' do
            InitLinters.any_instance.stubs(:github_organisation).returns('org')
            InitLinters.any_instance.stubs(:github_full_repo_name).returns('org/app')
            Octokit::Client.expects(:new).with(access_token: 'secret').returns(client = mock)
            client.expects(:add_team_repository).with('org/code-standards-team', 'org/app', permission: 'push')

            with_github_token('secret') { run_generator }
          end

          test 'eslint npm install pins exact versions without install scripts' do
            command = InitLinters::NPM_INSTALL_ESLINT

            assert_includes command, '--ignore-scripts'
            assert_includes command, '--save-exact'
            command.split.grep(/@/).each do |package|
              assert_match(/\A[a-z-]+@\d+\.\d+\.\d+\z/, package)
            end
          end

          test 'swiftlint build phase added to xcode project' do
            prepare_xcode_project

            run_generator

            assert_file 'XcodeApp.xcodeproj/project.pbxproj' do |content|
              assert_match(InitLinters::LINTING_BUILD_PHASE, content)
              assert_match(InitLinters::LINTING_BUILD_PHASE_DETAILS, content)
            end

            run_generator [], behavior: :revoke

            assert_file 'XcodeApp.xcodeproj/project.pbxproj' do |content|
              refute_match(InitLinters::LINTING_BUILD_PHASE, content)
              refute_match(InitLinters::LINTING_BUILD_PHASE_DETAILS, content)
            end
          end

          test 'swiftlint build phase added only to the main target of a multi-target xcode project' do
            prepare_xcode_project
            pbxproj = destination_root.join('XcodeApp.xcodeproj/project.pbxproj')
            content = File.read(pbxproj)
            # Add a test target, defined before the app target, and listed after it in the project
            test_target = <<~TARGET
              \t\t2FF0B6002AAF5257001F5DEE /* XcodeAppTests */ = {
              \t\t\tisa = PBXNativeTarget;
              \t\t\tbuildPhases = (
              \t\t\t\t2FF0B6012AAF5257001F5DEE /* Sources */,
              \t\t\t);
              \t\t\tname = XcodeAppTests;
              \t\t};
            TARGET
            content.sub!("/* Begin PBXNativeTarget section */\n", "\\0#{test_target}")
            content.sub!("\t\t\t\t2FF0B60B2AAF5257001F5DEE /* XcodeApp */,\n",
                         "\\0\t\t\t\t2FF0B6002AAF5257001F5DEE /* XcodeAppTests */,\n")
            File.write(pbxproj, content)

            run_generator

            assert_file 'XcodeApp.xcodeproj/project.pbxproj' do |content|
              assert_equal 1, content.scan(InitLinters::LINTING_BUILD_PHASE).size
              assert_includes content, "/* XcodeApp */ = {\n\t\t\tisa = PBXNativeTarget;\n" \
                                       "\t\t\tbuildConfigurationList = 2FF0B61A2AAF5258001F5DEE " \
                                       "/* Build configuration list for PBXNativeTarget \"XcodeApp\" */;\n" \
                                       "\t\t\tbuildPhases = (\n#{InitLinters::LINTING_BUILD_PHASE}"
              assert_equal 1, content.scan(InitLinters::LINTING_BUILD_PHASE_DETAILS).size
            end
          end

          test 'swiftlint build phase added to xcode project without a resources build phase' do
            prepare_xcode_project
            pbxproj = destination_root.join('XcodeApp.xcodeproj/project.pbxproj')
            content = File.read(pbxproj)
            content.sub!(%r{/\* Begin PBXResourcesBuildPhase section \*/.*?/\* End PBXResourcesBuildPhase section \*/\n\n}m, '')
            File.write(pbxproj, content)

            run_generator

            assert_file 'XcodeApp.xcodeproj/project.pbxproj' do |content|
              assert_includes content, InitLinters::LINTING_BUILD_PHASE
              assert_includes content, InitLinters::LINTING_BUILD_PHASE_DETAILS
            end
          end

          test 'xcode project left unchanged when the swiftlint build phase cannot be fully added' do
            prepare_xcode_project
            pbxproj = destination_root.join('XcodeApp.xcodeproj/project.pbxproj')
            content = File.read(pbxproj).sub("/* Begin PBXSourcesBuildPhase section */\n", '')
            File.write(pbxproj, content)

            run_generator

            assert_file 'XcodeApp.xcodeproj/project.pbxproj', content
          end

          test 'megalinter badge added to the readme badge panel' do
            File.write(destination_root.join('README.md'), "# App\n\n#{ReadmeBadge::BADGE_HOLDER_END_TAG}")
            ReadmeBadge.any_instance.stubs(:github_full_repo_name).returns('org/app')

            run_generator

            actions_url = 'https://github.com/org/app/actions/workflows/mega-linter.yml'
            assert_file 'README.md' do |content|
              assert_includes content, "[![MegaLinter](#{actions_url}/badge.svg)](#{actions_url})\n" \
                                       "#{ReadmeBadge::BADGE_HOLDER_END_TAG}"
            end
          end

          test 'megalinter badge skipped without a readme badge panel' do
            File.write(destination_root.join('README.md'), "# App\n")
            ReadmeBadge.any_instance.stubs(:github_full_repo_name).returns('org/app')

            run_generator

            assert_file 'README.md', "# App\n"
          end

          private

          def with_github_token(token)
            original = ENV.fetch('GITHUB_TOKEN', nil)
            ENV['GITHUB_TOKEN'] = token
            yield
          ensure
            ENV['GITHUB_TOKEN'] = original
          end

          # This method will copy a vanilla Rakefile into the destination folder
          def prepare_xcode_project
            xcode_project_destination_directory = destination_root.join('XcodeApp.xcodeproj')
            FileUtils.mkdir(xcode_project_destination_directory)
            FileUtils.copy WayOfWorking::CodeLinting::Hdi.root.join('test', 'resources', 'XcodeApp.xcodeproj', 'project.pbxproj'),
                           xcode_project_destination_directory.join('project.pbxproj')
          end
        end
      end
    end
  end
end
