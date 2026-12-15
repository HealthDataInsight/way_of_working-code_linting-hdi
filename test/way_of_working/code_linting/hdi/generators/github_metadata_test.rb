# frozen_string_literal: true

require 'test_helper'
require 'tmpdir'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        class GithubMetadataTest < Minitest::Test
          # Minimal host for the concern
          class Host
            include GithubMetadata

            public :github_organisation, :github_repo_name, :github_full_repo_name

            attr_reader :destination_root

            def initialize(destination_root)
              @destination_root = destination_root
            end
          end

          def test_reads_github_https_and_ssh_remotes
            {
              'https://github.com/org/app.git' => 'org/app',
              'https://github.com/org/my.app' => 'org/my.app',
              'git@github.com:org/app.git' => 'org/app',
              'ssh://git@github.com/org/app' => 'org/app'
            }.each do |remote, expected|
              assert_equal expected, metadata_for(remote).github_full_repo_name, remote
            end
          end

          # The org ends up in CODEOWNERS and the README, so a crafted remote mustn't add owners or Markdown
          def test_ignores_crafted_and_non_github_remotes
            [
              'https://github.com/evil @attacker/app',
              'https://github.com/org/app)[![x](https://example.com/x.svg)',
              'https://gitlab.com/org/app.git',
              'https://github.com.example.com/org/app'
            ].each do |remote|
              host = metadata_for(remote)

              assert_nil host.github_organisation, remote
              assert_nil host.github_full_repo_name, remote
            end
          end

          def test_destination_root_is_not_passed_through_a_shell
            Dir.mktmpdir do |dir|
              root = File.join(dir, '$(touch pwned)')
              FileUtils.mkdir_p(root)

              assert_nil Host.new(root).github_organisation
              refute File.exist?(File.join(Dir.pwd, 'pwned'))
              refute File.exist?(File.join(dir, 'pwned'))
            end
          end

          private

          def metadata_for(remote)
            dir = Dir.mktmpdir
            system('git', 'init', '-q', dir, exception: true)
            system('git', '-C', dir, 'config', 'remote.origin.url', remote, exception: true)
            Host.new(dir).tap(&:github_organisation)
          ensure
            FileUtils.rm_rf(dir)
          end
        end
      end
    end
  end
end
