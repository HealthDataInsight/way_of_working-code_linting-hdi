# frozen_string_literal: true

module WayOfWorking
  module CodeLinting
    module Hdi
      module Generators
        # The Xcode build phase that runs SwiftLint, injected by InitLinters
        module XcodeBuildPhase
          # Every target that compiles code has a Sources build phase, unlike Resources
          LINTING_BUILD_PHASE_DETAILS_ANCHOR = "/* Begin PBXSourcesBuildPhase section */\n"
          LINTING_BUILD_PHASE =
            "				2F0882F42AAB152D00DB0B2B /* ShellScript */,\n"
          LINTING_BUILD_PHASE_DETAILS = <<~CONFIG
            /* Begin PBXShellScriptBuildPhase section */
            \t\t2F0882F42AAB152D00DB0B2B /* ShellScript */ = {
            \t\t\tisa = PBXShellScriptBuildPhase;
            \t\t\tbuildActionMask = 2147483647;
            \t\t\tfiles = (
            \t\t\t);
            \t\t\tinputFileListPaths = (
            \t\t\t);
            \t\t\tinputPaths = (
            \t\t\t);
            \t\t\toutputFileListPaths = (
            \t\t\t);
            \t\t\toutputPaths = (
            \t\t\t);
            \t\t\trunOnlyForDeploymentPostprocessing = 0;
            \t\t\tshellPath = /bin/sh;
            \t\t\tshellScript = "if [[ \\"$(uname -m)\\" == arm64 ]]; then\\n    export PATH=\\"/opt/homebrew/bin:$PATH\\"\\nfi\\n\\nif which swiftlint > /dev/null; then\\n  swiftlint\\nelse\\n  echo \\"warning: SwiftLint not installed, download from https://github.com/realm/SwiftLint\\"\\nfi\\n";
            \t\t};
            /* End PBXShellScriptBuildPhase section */

          CONFIG
        end
      end
    end
  end
end
