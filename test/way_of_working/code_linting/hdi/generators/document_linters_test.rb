require 'test_helper'
require 'nokogiri'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # This class tests the Linter::Init Thor Group (generator)
        class DocumentLintersTest < Rails::Generators::TestCase
          tests WayOfWorking::CodeLinting::Hdi::Generators::Init
          destination WayOfWorking::CodeLinting::Hdi.root.join('tmp/generators')
          setup :prepare_destination

          test 'files are created and revoked' do
            run_generator

            assert_file 'docs/way_of_working/code-linting/index.md'
            assert_file 'docs/way_of_working/code-linting/linters.md'

            run_generator [], behavior: :revoke

            assert_no_file 'docs/way_of_working/code-linting/index.md'
            assert_no_file 'docs/way_of_working/code-linting/linters.md'
          end

          # Regression: a heading-only h2 (e.g. "Comments") with no linter table
          # must not raise or produce empty sections. See issue #23.
          test 'sections with no linter rows are skipped' do
            gen = WayOfWorking::CodeLinting::Hdi::Generators::DocumentLinters.new
            gen.stubs(:enabled_linters).returns([])
            gen.stubs(:parse_linter_types_html).
              yields('Languages', [linter_row]).
              then.yields('Comments', [])

            assert_nothing_raised { gen.prepare_linter_lists }

            types = gen.instance_variable_get(:@types)
            assert_equal ['Languages'], types.keys
          end

          test 'scraped rows are validated and escaped before reaching the docs' do
            gen = WayOfWorking::CodeLinting::Hdi::Generators::DocumentLinters.new
            gen.stubs(:enabled_linters).returns(%w[RUBY_RUBOCOP RUBY_EVIL])
            gen.stubs(:say_status)
            gen.stubs(:parse_linter_types_html).yields('Languages', [
                                                         linter_row,
                                                         linter_row(href: 'javascript:alert(1)'),
                                                         linter_row(href: 'https://evil.example/x'),
                                                         linter_row(constant: 'X) <b>'),
                                                         linter_row(name: 'x](y) <img src=x> [|', constant: 'RUBY_EVIL',
                                                                    href: '../descriptors/a(b)')
                                                       ])

            gen.prepare_linter_lists

            linters = gen.instance_variable_get(:@types)['Languages']
            assert_equal ['[RuboCop](https://megalinter.io/latest/descriptors/ruby_rubocop)',
                          '[x\\]\\(y\\) \\<img src=x\\> \\[\\|](https://megalinter.io/latest/descriptors/a%28b%29)'],
                         linters.map(&:details)
          end

          test 'escape_markdown neutralises Markdown and HTML metacharacters' do
            assert_equal '\\<b\\> \\| a\\_b', SupportedLinter.escape_markdown("<b>\n| a_b")
          end

          private

          def linter_row(name: 'RuboCop', constant: 'RUBY_RUBOCOP', href: '../descriptors/ruby_rubocop')
            html = Nokogiri::HTML::DocumentFragment.parse('<table><tbody><tr><td></td><td>Ruby</td><td></td></tr></tbody></table>')
            cell = html.css('td').last
            cell.add_child(Nokogiri::XML::Node.new('a', html.document).tap { |a| a.content = name })
            cell.add_child(Nokogiri::XML::Node.new('a', html.document).tap { |a| a.content = constant })
            cell.css('a').first['href'] = href
            html.css('tbody tr').first
          end
        end
      end
    end
  end
end
