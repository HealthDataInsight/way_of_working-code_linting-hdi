# frozen_string_literal: true

require 'way_of_working/audit/github/rules/base'

module WayOfWorking
  module CodeLinting
    # The namespace for this plugin
    module Hdi
      # This rule checks the repo has the MegaLinter files exactly as templated and the README badge.
      class GithubAuditRule < ::WayOfWorking::Audit::Github::Rules::Base
        SOURCE_FILES = %w[
          .github/workflows/mega-linter.yml
          .github/linters/rubocop_defaults.yml
          .rubocop
          .yamllint.yml
        ].freeze

        source_root WayOfWorking::CodeLinting::Hdi.source_root

        def validate
          SOURCE_FILES.each do |path|
            @errors << "#{path} is missing or does not match the template" unless repo_file_matches_source_file?(path)
          end

          @errors << '.mega-linter.yml is missing or does not match the template' unless megalinter_config_matches?
          @errors << 'No HDI MegaLinter README Badge' unless megalinter_badge?
        end

        private

        # init adds the ESLint settings to .mega-linter.yml in repos with JavaScript, so accept either
        def megalinter_config_matches?
          remote_content = repo_file_contents('.mega-linter.yml')
          return false if remote_content.nil?

          template = File.read(source_file_path('.mega-linter.yml'))
          with_eslint = template.sub('SHOW_ELAPSED_TIME:',
                                     "#{Generators::InitLinters::MEGALINTER_ESLINT_CONFIG}SHOW_ELAPSED_TIME:")

          [template, with_eslint].map { |text| normalise_text(text) }.include?(normalise_text(remote_content))
        end

        # Accepts the badge init adds and the older workflow-name URL
        def megalinter_badge?
          %w[actions/workflows/mega-linter.yml workflows/MegaLinter].any? do |path|
            readme_content.include?("[![MegaLinter](https://github.com/#{@repo_name}/#{path}/badge.svg")
          end
        end
      end

      ::WayOfWorking::Audit::Github::Rules::Registry.register(
        GithubAuditRule, 'HDI MegaLinter GitHub Action and README badge'
      )
    end
  end
end
