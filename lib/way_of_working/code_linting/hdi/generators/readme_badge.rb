# frozen_string_literal: true

require 'thor'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # Adds the MegaLinter status badge to the README badge panel created by `init readme_badge`
        class ReadmeBadge < Thor::Group
          include Thor::Actions
          include GithubMetadata

          BADGE_HOLDER_END_TAG = "<!-- Way of Working: Badge Holder End -->\n"

          def add_badge_to_readme
            readme = File.join(destination_root, 'README.md')
            return unless File.exist?(readme) && File.read(readme).include?(BADGE_HOLDER_END_TAG)
            return unless github_full_repo_name

            actions_url = "https://github.com/#{github_full_repo_name}/actions/workflows/mega-linter.yml"
            insert_into_file 'README.md', "[![MegaLinter](#{actions_url}/badge.svg)](#{actions_url})\n",
                             before: BADGE_HOLDER_END_TAG
          end
        end
      end
    end
  end
end
