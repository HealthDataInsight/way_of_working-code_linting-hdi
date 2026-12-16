# frozen_string_literal: true

require 'active_support'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # This concern provides methods to get GitHub metadata
        module GithubMetadata
          extend ActiveSupport::Concern

          # The same remote pattern way_of_working uses for its README badges. The org and repo end
          # up in the README, CODEOWNERS and GitHub API calls, so any other remote is ignored.
          GITHUB_REMOTE = %r{
            \A(?:https://|ssh://git@|git@)github\.com[:/]
            ([A-Za-z0-9](?:[A-Za-z0-9-]{0,38}))/([A-Za-z0-9._-]{1,100}?)
            (?:\.git)?/?\z
          }x

          private

          def code_standards_team
            'code-standards-team'
          end

          def github_organisation
            github_remote_match&.[](1)
          end

          def github_repo_name
            github_remote_match&.[](2)
          end

          def github_full_repo_name
            "#{github_organisation}/#{github_repo_name}" if github_remote_match
          end

          def github_remote_match
            return @github_remote_match if defined?(@github_remote_match)

            # Argument array, not a shell string, so destination_root can't inject commands.
            # Reads the configured URL, as `remote get-url` applies local url.*.insteadOf rewrites
            remote_url = IO.popen(['git', '-C', destination_root.to_s, 'config', '--get', 'remote.origin.url'],
                                  err: File::NULL, &:read).strip
            @github_remote_match = remote_url.match(GITHUB_REMOTE)
          end
        end
      end
    end
  end
end
