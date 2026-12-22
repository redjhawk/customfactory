# Local gates of this repository (see .factory/local/README.md). Sourced by the factory after its core gates.
# shellcheck shell=bash

# Releases are daily (docs/RELEASING.md): a change no longer raises core/VERSION nor writes CHANGELOG.md; it leaves
# its own fragment, changelog.d/<issue>.md, with the step the agent chose (prompts/implement.md) and its entry.
# auto-release.yml turns the pending fragments into one release a day. This checks the change kept to that.
local_gate_green() {
  local base frag msg
  base=$(git merge-base HEAD "origin/$FACTORY_BASE_BRANCH" 2>/dev/null) ||
    { echo "cannot find the merge base of HEAD and origin/$FACTORY_BASE_BRANCH"; return 1; }
  git diff --quiet "$base" -- core/VERSION ||
    { echo "core/VERSION changed: releases are daily now; put the step in changelog.d/$ISSUE.md and leave core/VERSION as it is"; return 1; }
  git diff --quiet "$base" -- CHANGELOG.md ||
    { echo "CHANGELOG.md changed: releases are daily now; put the entry in changelog.d/$ISSUE.md and leave CHANGELOG.md as it is"; return 1; }
  frag=changelog.d/$ISSUE.md
  [ -f "$frag" ] || { echo "$frag is missing: every change leaves its changelog fragment (format: changelog.d/README.md)"; return 1; }
  msg=$(tools/release.sh check "$frag" 2>&1) || { echo "$msg"; return 1; }
}
