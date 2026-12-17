<!-- markdownlint-disable-file MD024 -->
# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- `init` installs the ESLint packages at exact versions with `--ignore-scripts`, and without `GITHUB_TOKEN` in the npm environment
- `exec` runs a pinned `mega-linter-runner` version instead of whatever npm serves as latest
- The test workflow no longer persists the checkout token in `.git/config` and only has `contents: read` permission
- The generated linters docs escape Markdown and HTML characters in text taken from the MegaLinter supported linters page, and skip rows whose link isn't an https megalinter.io URL or whose linter id isn't a MegaLinter-style constant
- The GitHub organisation is read from the configured `origin` URL, so it's still found when git `url.*.insteadOf` rewrites are set
- `init` starts CODEOWNERS and `.gitignore` entries on a new line when the existing file doesn't end with one, instead of merging them into its last line
- `init` no longer treats JavaScript under `node_modules/`, `vendor/`, `public/`, `coverage/` or `megalinter-reports/` as a JavaScript project, so it doesn't set up ESLint for it
- `init` says it is skipping the code-standards-team access grant when `GITHUB_TOKEN` isn't set, instead of attempting it unauthenticated (the netrc fallback it mentioned never worked)
- `init` adds the SwiftLint build phase to the Xcode project's main target only, instead of sharing it across every target
- `init` adds the SwiftLint build phase to Xcode projects without a Resources build phase, and leaves the project file untouched if it can't add the whole phase
- `init` skips the linters docs with a warning, instead of aborting before the README badge step, when the MegaLinter supported linters page can't be fetched (now with explicit timeouts) or has rows without the expected cells
- `init` no longer fails when an existing `.mega-linter.yml` is empty, has no `ENABLE_LINTERS` list, or uses YAML aliases or dates, and reads it once instead of once per linter
- `exec` passes its own path argument to RuboCop instead of reading the process's command-line arguments, so it also works when run programmatically

## [1.3.0] - 2026-12-15

### Added

- `way_of_working init code_linting` now adds the MegaLinter status badge to the README badge panel (created by `init readme_badge`) when the project has a GitHub remote
- The init command copies a `.yamllint.yml` config (protected in CODEOWNERS)

### Changed

- The generated code linting docs now say the shared config files must match the templates, and to propose changes upstream, instead of telling teams to modify them as needed
- Requires way_of_working `~> 2.3`; the GitHub audit rule can be run on its own with `audit_github --rule code_linting/hdi`
- The GitHub audit rule now requires the MegaLinter workflow, `.mega-linter.yml` (with or without the ESLint settings `init` adds for JavaScript), `.github/linters/rubocop_defaults.yml`, `.rubocop` and `.yamllint.yml` to match their templates exactly, ignoring line endings and trailing blank space.
  Before, it only checked for a workflow named "MegaLinter", and the other files passed if the template appeared anywhere in them, so content such as an extra workflow job could be added around it.
  Repos that changed these files will fail until they rerun `way_of_working init code_linting`. It accepts both the new `actions/workflows/mega-linter.yml` and the older `workflows/MegaLinter` badge URLs

### Fixed

- MegaLinter's ESLint pre-command runs `npm ci --include=dev`, so it installs the project's dev dependencies (eslint and its plugins) even when `NODE_ENV=production`
- Requiring the plugin no longer loads Octokit and Nokogiri, so it no longer undoes way_of_working 2.2's faster startup for every command
- The GitHub audit rule is no longer loaded inside `rescue LoadError`, so a rule that fails to load now raises instead of silently disappearing from the audit

### Security

- The MegaLinter workflow template no longer uses the `PAT` secret or leaves a token in the checkout (`persist-credentials: false`), and has only read access to repository contents, as MegaLinter runs PR-controlled code; the commented-out apply-fixes steps, which needed those, are removed
- The MegaLinter workflow template now also runs on every commit pushed to a pull request (`synchronize`, and `reopened`), so secret scanning and SAST check every commit in a PR, not only the first. It also runs on pushes to `main`, where it lints the whole codebase; before, `VALIDATE_ALL_CODEBASE` could never be true.
- The MegaLinter workflow template pins every action to a commit SHA, including the HDI MegaLinter flavor (was `@main`) and `actions/checkout` v7.0.1, so a push or a moved tag in those repositories can't change what runs in every repo using it
- `init code_linting` only uses a `github.com` HTTPS or SSH remote with a valid owner and repo name. Before, a crafted remote could add code owners to `CODEOWNERS`, write extra Markdown into the README, or change the org passed to the GitHub API
- `init code_linting` no longer reads the git remote through a shell, so a project path containing shell syntax such as `$(…)` can't run commands

## [1.2.0] - 2026-11-16

### Added

- JavaScript projects get `npm run lint` and `npm run lint:fix` scripts in `package.json` (#14)

### Changed

- Replaced the `.eslintrc.js` and `.eslintignore` templates with an ESLint flat config (`eslint.config.js`) using neostandard, as MegaLinter's bundled ESLint no longer reads legacy config; MegaLinter now runs the project's own eslint
- Removed linters that MegaLinter no longer ships from the `.mega-linter.yml` template; their replacements (e.g. `REPOSITORY_SECRETLINT`, `REPOSITORY_CHECKOV`, `REPOSITORY_GIT_DIFF`, `SPELL_LYCHEE`) were already enabled

### Removed

- The `.github/linters/.markdown-link-check.json` template, as MegaLinter no longer ships markdown-link-check; the generator now deletes it from existing projects

### Fixed

- MegaLinter no longer runs out of runner disk space: the HDI custom flavor action now frees space before pulling its image (HealthDataInsight/megalinter-custom-flavor-hdi#2)

## [1.1.2] - 2026-06-08

### Changed

- Bumped the `way_of_working` dependency to `~> 2.1`

## [1.1.1] - 2025-11-28

### Changed

- Updated GitHub rule signatures
- Removed Zeitwerk ignore to make it happier

## [1.1.0] - 2025-10-15

### Added

- Switched from Standard to ESLint (with Standard rules) to enable us to add Cypress and Jasmine globals
- Added CODEOWNERS protection of the linting standards files

### Changed

- Switched to MegaLinter v9
- Updated the linting GitHub workflow in line with upstream changes
- Rewritten the documentation to be easier to read for both humans and LLMs.

## [1.0.0] - 2025-01-27

### Added

- Added a document command to update the list of used and available linters
- Added Swiftlint build phase to Xcode projects
- Added MegaLinter for linting common file formats with generator command and rake task
- Added a GitHub audit rule to check that linting is used and configured correctly

[unreleased]: https://github.com/HealthDataInsight/way_of_working-code_linting-hdi/compare/v1.3.0...HEAD
[1.3.0]: https://github.com/HealthDataInsight/way_of_working-code_linting-hdi/compare/v1.2.0...v1.3.0
[1.2.0]: https://github.com/HealthDataInsight/way_of_working-code_linting-hdi/compare/v1.1.2...v1.2.0
[1.1.2]: https://github.com/HealthDataInsight/way_of_working-code_linting-hdi/compare/v1.1.1...v1.1.2
[1.1.1]: https://github.com/HealthDataInsight/way_of_working-code_linting-hdi/compare/v1.0.0...v1.1.1
[1.1.0]: https://github.com/HealthDataInsight/way_of_working-code_linting-hdi/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/HealthDataInsight/way_of_working-code_linting-hdi/releases/tag/v1.0.0
