# frozen_string_literal: true

require 'active_support'
require 'active_support/core_ext/string/inflections'
require 'thor'
require 'way_of_working/paths'

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # This class is responsible for generating linter documentation
        class DocumentLinters < Thor::Group
          include Thor::Actions # Mixin for action methods provided by Thor
          include GithubMetadata

          # Set the source root for the templates
          source_root ::WayOfWorking::CodeLinting::Hdi.source_root

          # URL of the supported linters
          SUPPORTED_LINTERS_URL = 'https://megalinter.io/latest/supported-linters/'

          # Method to prepare the list of linters from the supported linters URL
          def prepare_linter_lists
            html = supported_linters_html
            # Leave the rest of init (e.g. the README badge) to run if the page can't be fetched
            return if html.nil?

            # Initialize an empty hash for linter types
            @types = {}

            # Iterate over each linter type in the parsed HTML
            parse_linter_types_html(html) do |type, html_rows|
              # Scraped page adds heading-only sections (e.g. "Comments") with no table
              next if html_rows.empty?

              @types[type] = []

              parse_linter_rows(html_rows) do |constant_name, language, name, link|
                # Create a new linter object and add it to the list
                @types[type] << SupportedLinter.new(language, constant_name, name, link,
                                                    enabled_linters)
              end
            end
          end

          # Method to create the linter documentation using a template
          def create_linters_documentation
            return if @types.nil?

            template 'docs/way_of_working/code-linting/linters.md'
            template 'docs/way_of_working/code-linting/index.md'
          end

          private

          def parse_linter_types_html(html)
            # Lazy-loaded so requiring the plugin doesn't slow every command
            require 'nokogiri'

            # Parse HTML from the supported linters URL
            doc = Nokogiri::HTML(html)

            doc.css('article h2').each do |h2|
              type = SupportedLinter.escape_markdown(h2.text.strip)

              yield type, h2.next_element&.css('tbody tr') || []
            end
          end

          def supported_linters_html
            require 'open-uri'
            require 'openssl'

            URI.parse(SUPPORTED_LINTERS_URL).read(open_timeout: 10, read_timeout: 30)
          rescue OpenURI::HTTPError, Net::ProtocolError, SocketError, SystemCallError, Timeout::Error, IOError,
                 OpenSSL::SSL::SSLError => e
            say_status :skip, "Linter documentation, couldn't fetch #{SUPPORTED_LINTERS_URL}: #{e.message}", :yellow
            nil
          end

          def parse_linter_rows(html_rows)
            # Iterate over each linter in the current type
            html_rows.each do |tr|
              tds = tr.css('td')
              name_anchor, constant_anchor = tds[2]&.css('a')
              # The page layout isn't ours, so skip rows that don't have the expected cells
              next skip_linter_row unless constant_anchor

              constant_name = constant_anchor.text
              language = tds[1].text.sub(/\s\([^)]+\)\z/, '')
              link = linter_link(name_anchor['href'])

              # The page is third-party content, so skip rows we can't safely write into the docs
              next skip_linter_row unless constant_name.match?(/\A[A-Z0-9_]+\z/) && link

              yield constant_name, language, name_anchor.text, link
            end
          end

          def skip_linter_row
            say_status :skip, "Unexpected linter row from #{SUPPORTED_LINTERS_URL}", :yellow
          end

          # Resolves the href against the page URL and only accepts https links on megalinter.io
          def linter_link(href)
            uri = URI.join(SUPPORTED_LINTERS_URL, href.to_s.strip)
            return unless uri.is_a?(URI::HTTPS) && uri.host == URI.parse(SUPPORTED_LINTERS_URL).host

            # Parentheses are valid in URLs but would end the Markdown link early
            uri.to_s.gsub('(', '%28').gsub(')', '%29')
          rescue URI::Error
            nil
          end

          # Load enabled linters from the YAML config file
          def enabled_linters
            return @enabled_linters if defined?(@enabled_linters)

            config_file = File.join(destination_root, '.mega-linter.yml')
            config = File.exist?(config_file) ? YAML.safe_load_file(config_file, aliases: true) : nil
            # An existing config may use DISABLE instead, or be empty
            @enabled_linters = config.is_a?(Hash) ? Array(config['ENABLE_LINTERS']) : []
          rescue Psych::Exception => e
            say_status :warning, "Couldn't read ENABLE_LINTERS from .mega-linter.yml: #{e.message}", :yellow
            @enabled_linters = []
          end
        end
      end
    end
  end
end
