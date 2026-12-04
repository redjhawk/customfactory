# Local gates of this repository (see .factory/local/README.md). Sourced by the factory after its core gates.
# shellcheck shell=bash

# Every change is a release: it raises core/VERSION above the base branch's and opens CHANGELOG.md with the
# entry of that version. The agent chose patch, minor or major (prompts/implement.md); this checks the result is
# one well-formed step, so the release workflow can tag it after the evaluations pass.
local_gate_green() {
  local base new
  base=$(git show "origin/$FACTORY_BASE_BRANCH:core/VERSION" 2>/dev/null) || { echo "cannot read core/VERSION on origin/$FACTORY_BASE_BRANCH"; return 1; }
  new=$(cat core/VERSION 2>/dev/null)
  [[ $new =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "core/VERSION is '$new', not X.Y.Z"; return 1; }
  local b1 b2 b3 n1 n2 n3
  IFS=. read -r b1 b2 b3 <<<"$base"; IFS=. read -r n1 n2 n3 <<<"$new"
  if ! { [ "$n1.$n2.$n3" = "$b1.$b2.$((b3 + 1))" ] || [ "$n1.$n2.$n3" = "$b1.$((b2 + 1)).0" ] || [ "$n1.$n2.$n3" = "$((b1 + 1)).0.0" ]; }; then
    echo "core/VERSION is $new: one patch, minor or major step above $base on $FACTORY_BASE_BRANCH is required ($b1.$b2.$((b3 + 1)), $b1.$((b2 + 1)).0 or $((b1 + 1)).0.0)"
    return 1
  fi
  local first
  first=$(grep -m1 '^## ' CHANGELOG.md)
  [[ $first =~ ^##\ ${new//./\\.}\ —\ [0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] ||
    { echo "the first entry of CHANGELOG.md is '$first', expected '## $new — YYYY-MM-DD'"; return 1; }
}
