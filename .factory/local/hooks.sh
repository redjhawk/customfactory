# Local hooks of this repository (see .factory/local/README.md). Sourced by the factory; run around its stages.
# shellcheck shell=bash

# The checkout creates the local base branch once, at the start of the run, and the factory then fetches and merges
# origin/<base> only. Tests that measure the change with `git diff main...HEAD` (tests/changelog-checks.test.sh)
# would count a daily release merged since then as an edit of the change. Before the stages that merge the base
# branch and run the suite, the local base branch is moved to the freshly fetched origin/<base>.
sync_local_base() {
  local base=$FACTORY_BASE_BRANCH
  [ "$(git branch --show-current)" != "$base" ] || return 0
  git fetch -q origin "$base" || { log "could not fetch origin/$base; local $base stays where it is"; return 0; }
  git branch -q -f "$base" "origin/$base" 2>/dev/null || log "could not move local $base to origin/$base"
}

hook_before_implement() { sync_local_base; }
hook_before_merge() { sync_local_base; }
