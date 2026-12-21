# shellcheck shell=bash
# Fresh fake issues for the factory's own tests (#128): a test file sources this file, then takes each issue it runs the
# factory on with ISSUE=$(fresh_issue). Not implemented yet (technical specification: docs/specifications/test-issues).
fresh_issue() {
  echo "fresh_issue: not implemented" >&2
  return 1
}
