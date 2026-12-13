# frozen_string_literal: true

require 'test_helper'
require 'base64'

module WayOfWorking
  module CodeLinting
    module Hdi
      class GithubAuditRuleTest < Minitest::Test
        Repo = Struct.new(:full_name)
        Response = Struct.new(:content)
        BADGE = '[![MegaLinter](https://github.com/org/app/actions/workflows/mega-linter.yml/badge.svg)]'

        def test_the_rule_is_registered
          # way_of_working (>= 2.1) ships the GitHub audit framework, so requiring the
          # plugin auto-registers this rule against the real registry (see hdi.rb).
          assert ::WayOfWorking::Audit::Github::Rules::Registry.rules.values.include?(GithubAuditRule)
          assert_equal [:way_of_working], GithubAuditRule.tags
          # Used by `audit_github --rule`; changing it is a breaking change
          assert_equal 'code_linting/hdi', GithubAuditRule.rule_id
        end

        def test_passes_with_the_templates_including_the_eslint_variant
          files = template_files
          files['.mega-linter.yml'] = files['.mega-linter.yml'].sub(
            'SHOW_ELAPSED_TIME:', "#{Generators::InitLinters::MEGALINTER_ESLINT_CONFIG}SHOW_ELAPSED_TIME:"
          )

          assert_equal :passed, audit(files).status
        end

        def test_fails_when_content_is_added_around_a_template
          files = template_files
          files['.github/workflows/mega-linter.yml'] += "  extra:\n    runs-on: ubuntu-latest\n"

          rule = audit(files)

          assert_equal :failed, rule.status
          assert_equal ['.github/workflows/mega-linter.yml is missing or does not match the template'], rule.errors
        end

        private

        def template_files
          (GithubAuditRule::SOURCE_FILES + ['.mega-linter.yml']).index_with { |path| Hdi.source_root.join(path).read }
        end

        def audit(files)
          client = mock('octokit')
          files.each do |path, content|
            client.stubs(:contents).with('org/app', path: path).returns(encoded(content))
          end
          client.stubs(:readme).returns(encoded("# App\n#{BADGE}\n"))

          GithubAuditRule.new(client, 'app', Repo.new('org/app'), [])
        end

        def encoded(content)
          Response.new(Base64.encode64(content))
        end
      end
    end
  end
end
