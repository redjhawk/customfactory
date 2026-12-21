#!/usr/bin/env bash
# #157 (FR-PRIOMIG-019, FR-PRIOMIG-020, TS-PRIOMIG-009, TS-PRIOMIG-010): the documentation of the priority migration
# says that the factory-update workflow cannot run the ranking agent, that its requests without a priority are then
# listed `no priority` (expected), and what the owner does instead. Static checks of core/docs/UPDATING.md (section
# "From 1.1 to 1.2") and of the CHANGELOG.md entry of its release, 1.2.5 (read by version). Offline.
set -uo pipefail
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# ---- reading the text ----
# section_of <file>: the section "## From 1.1 to 1.2…" of an UPDATING.md, its heading up to the next "## " heading.
section_of() { awk '/^## / {on = ($0 ~ /^## From 1\.1 to 1\.2([^0-9.]|$)/)} on' "$1"; }
# paragraphs (stdin: markdown): one line per paragraph or list item, without code blocks, headings, backticks and bold.
paragraphs() {
  awk '
    function flush() { if (buf != "") print buf; buf = "" }
    /^[[:space:]]*```/ {flush(); code = !code; next}
    code {next}
    /^[[:space:]]*$/ {flush(); next}
    /^#/ {flush(); next}
    /^[[:space:]]*[-*][[:space:]]/ {flush()}
    {buf = (buf == "" ? $0 : buf " " $0)}
    END {flush()}' | sed -E 's/`//g; s/\*\*//g; s/^[[:space:]]*[-*][[:space:]]+//'
}
# sentences (stdin: markdown): one line per sentence of its prose.
sentences() { paragraphs | sed -E 's/([.!?])[[:space:]]+/\1\n/g' | sed '/^[[:space:]]*$/d'; }
# all_of <regex>... (stdin: lines): the lines that match every regex, case-insensitively.
all_of() {
  local lines r
  lines=$(cat)
  for r in "$@"; do lines=$(grep -iE -- "$r" <<<"$lines"); done
  printf '%s' "$lines"
}
# The words of the case catalogue.
WF='factory-update|workflow'
NEG_RUN="cannot|can not|can't|does not run|doesn't run|never runs|is not run|will not run|won't run"
# A sentence about the ranking agent in the workflow counts as negated only when a negation applies to the run itself:
# words such as "local", "instead" or "unlike" elsewhere in the sentence do not negate it.
NEGATED="$NEG_RUN|unable to run|not able to run|cannot be run|can not be run"
LOCAL_ADVICE=('factory update' 'local' 'claude' 'signed in|logged in|authenticated' 'before' 'merg')

# ---- the checks, each on an UPDATING.md given as a file (so that they can be tried on planted copies) ----
no_section() { [ -n "$(section_of "$1")" ] || echo "$1 has no section \"## From 1.1 to 1.2\""; }
workflow_cannot_rank() { # TC-001
  no_section "$1"
  [ -n "$(section_of "$1" | sentences | all_of "$WF" 'ranking agent' "$NEG_RUN")" ] ||
    echo "no sentence of the section says that the factory-update workflow cannot run the ranking agent"
}
no_priority_expected() { # TC-002
  no_section "$1"
  [ -n "$(section_of "$1" | paragraphs | all_of "$WF" 'no priority' 'expected' '(without|no)( a| any)? (MoSCoW|priority) label|unlabell?ed')" ] ||
    echo "no paragraph of the section says that, in the workflow, requests stay without a MoSCoW label, are listed no priority, and that this is expected"
}
local_or_by_hand() { # TC-003
  no_section "$1"
  [ -n "$(section_of "$1" | sentences | all_of "${LOCAL_ADVICE[@]}")" ] ||
    echo "no sentence of the section advises running factory update locally with claude signed in before the update pull request is merged"
  [ -n "$(section_of "$1" | sentences | all_of 'by hand' 'no priority' 'MoSCoW|priority label')" ] ||
    echo "no sentence of the section advises labelling by hand each request listed no priority with one MoSCoW label"
}
after_merge_by_hand() { # TC-004
  local par found=""
  no_section "$1"
  while IFS= read -r par; do
    [ -n "$(sentences <<<"$par" | all_of 'merg' '(not|never|no longer|n.t) run (again|a second time)')" ] || continue
    grep -qi 'by hand' <<<"$par" && found=1
  done < <(section_of "$1" | paragraphs)
  [ -n "$found" ] || echo "the section does not say that after the merge the migration does not run again and only labelling by hand remains"
}
never_says_workflow_ranks() { # TC-005
  local mentions
  no_section "$1"
  mentions=$(section_of "$1" | sentences | all_of "$WF" 'ranking agent')
  [ -n "$mentions" ] || echo "no sentence of the section speaks of the ranking agent in the factory-update workflow"
  [ -z "$mentions" ] || grep -viE -- "$NEGATED" <<<"$mentions" | sed 's/^/a sentence suggests that the workflow runs the ranking agent: /'
}
planted() { # planted <name> <text of the file>: a planted UPDATING.md; prints its path
  printf '%s\n' "$2" >"$TMP/$1.md"
  echo "$TMP/$1.md"
}
# The section as it may be written, and as it must not be.
GOOD=$'# Updating\n\n## From 1.1 to 1.2: migration to request priorities\n\nThe migration runs once.\n\nThe `factory-update` workflow cannot run the ranking agent (it installs neither `claude` nor its token).\n\n## What an update changes\n\nNothing.'
OUTSIDE=$'# Updating\n\n## Update through a pull request (recommended)\n\nThe `factory-update` workflow cannot run the ranking agent.\n\n## From 1.1 to 1.2: migration to request priorities\n\nThe migration runs once.\n\n## What an update changes\n\nNothing.'
POSITIVE=$'# Updating\n\n## From 1.1 to 1.2: migration to request priorities\n\nThe `factory-update` workflow cannot run the ranking agent.\n\nIn the `factory-update` workflow, the ranking agent gives each request its priority.\n\n## Next\n\nNothing.'
UNLIKE=$'# Updating\n\n## From 1.1 to 1.2: migration to request priorities\n\nThe `factory-update` workflow cannot run the ranking agent.\n\nUnlike a local update, the `factory-update` workflow runs the ranking agent.\n\n## Next\n\nNothing.'
INSTEAD=$'# Updating\n\n## From 1.1 to 1.2: migration to request priorities\n\nThe `factory-update` workflow cannot run the ranking agent.\n\nIn the workflow the ranking agent gives the priorities instead.\n\n## Next\n\nNothing.'

UPD=core/docs/UPDATING.md

echo "core/docs/UPDATING.md, From 1.1 to 1.2 (FR-PRIOMIG-019)"
expect "TC-001 the section says that the factory-update workflow cannot run the ranking agent" "$(workflow_cannot_rank "$UPD")"
p=""
[ -z "$(workflow_cannot_rank "$(planted good "$GOOD")")" ] || p+="the check refuses the sentence written inside the section"$'\n'
[ -n "$(workflow_cannot_rank "$(planted outside "$OUTSIDE")")" ] || p+="the check accepts the sentence written in another section of the file"$'\n'
expect "TC-001 the check finds the sentence only inside the section, not elsewhere in the file" "$p"

expect "TC-002 the section says that requests updated by the workflow stay without a MoSCoW label, are listed no priority, and that this is expected" "$(no_priority_expected "$UPD")"

expect "TC-003 the section advises running factory update locally with claude signed in before the merge, or labelling each no priority request by hand" "$(local_or_by_hand "$UPD")"

expect "TC-004 the section says that after the merge the migration does not run again and only labelling by hand remains" "$(after_merge_by_hand "$UPD")"

expect "TC-005 every sentence of the section about the ranking agent in the workflow is negated, and there is one" "$(never_says_workflow_ranks "$UPD")"
p=""
[ -z "$(never_says_workflow_ranks "$(planted good5 "$GOOD")")" ] || p+="the check refuses a negated sentence"$'\n'
grep -qF 'gives each request its priority' <<<"$(never_says_workflow_ranks "$(planted positive "$POSITIVE")")" ||
  p+="the check does not find a planted sentence saying the workflow's ranking agent gives a priority"$'\n'
grep -qF 'Unlike a local update' <<<"$(never_says_workflow_ranks "$(planted unlike "$UNLIKE")")" ||
  p+="the check does not find a planted positive sentence that contains \"unlike\" and \"local\""$'\n'
grep -qF 'gives the priorities instead' <<<"$(never_says_workflow_ranks "$(planted instead "$INSTEAD")")" ||
  p+="the check does not find a planted positive sentence that contains \"instead\""$'\n'
expect "TC-005 the check finds a sentence that says the workflow's ranking agent gives requests a priority" "$p"

S=$(section_of "$UPD")
p=""
for kept in '- **Priorities of open requests.**' '- **`ai-dev`.**' '- **AI requests.**' '- **Loose issues.**' \
  '`--dry-run` lists the plan without changing anything on GitHub or running the ranking agent.' '**Review afterwards:**' \
  'gh issue edit <n> --add-label priority:must --remove-label priority:high' 'gh issue edit <n> --add-label priority:should' \
  "gh issue list --state all -l ai-dev --limit 1000 --json number -q '.[].number' |"; do
  grep -qF -- "$kept" <<<"$S" || p+="the section no longer has: $kept"$'\n'
done
p+=$(awk '/^## / {mig = ($0 ~ /1\.2(\.0)?([^0-9.]|$)/)} !mig && /priority:(high|low)/ {print FILENAME ":" FNR ": priority:high/low outside the 1.2 section: " $0}' "$UPD")
expect "TC-006 the section keeps its bullets, --dry-run, Review afterwards and gh issue edit commands; priority:high/low appear only in it" "$p"

# ---- CHANGELOG.md (FR-PRIOMIG-020) ----
echo "CHANGELOG.md (FR-PRIOMIG-020)"
# The release of #157 is 1.2.5. Its entry is read by version, so that later releases, with their own entries on top
# (and no upgrade notes when there is nothing to do), keep passing.
# entry_of <version> (stdin: a changelog): the section "## <version> …", heading included.
entry_of() { awk -v h="## $1" '$0 == h || index($0, h " ") == 1 {on = 1; print; next} on && /^## / {exit} on'; }
# upgrade_notes (stdin: an entry): its "### Upgrade notes" subsection, without its heading.
upgrade_notes() { awk '/^### Upgrade notes[[:space:]]*$/ {on = 1; next} /^##/ {on = 0} on'; }
ENTRY=$(entry_of 1.2.5 <CHANGELOG.md)
NOTES=$(upgrade_notes <<<"$ENTRY")
VERSION=$(tr -d '[:space:]' <core/VERSION)

# release_entry_problems <version in core/VERSION> (stdin: a changelog): what is wrong with its 1.2.5 entry.
release_entry_problems() {
  local entry heading
  entry=$(entry_of 1.2.5)
  heading=$(head -n 1 <<<"$entry")
  if [ -z "$entry" ]; then
    echo "CHANGELOG.md has no entry ## 1.2.5"
  elif [[ ! $heading =~ ^##\ 1\.2\.5\ —\ [0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
    echo "the 1.2.5 entry's heading is not \"## 1.2.5 — <date>\": $heading"
  fi
  [[ $1 =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [ "$(printf '%s\n%s\n' "$1" 1.2.5 | sort -V | head -n 1)" = 1.2.5 ] ||
    echo "core/VERSION ($1) is not at least 1.2.5"
}
p=$(release_entry_problems "$VERSION" <CHANGELOG.md)
CL_LATER=$'# Changelog\n\n## 1.2.6 — 2026-12-16\n\n### Changes\n\n- Something else.\n\n## 1.2.5 — 2026-12-15\n\n### Upgrade notes\n\n- Notes.\n\n## 1.2.4 — 2026-12-14\n'
[ -z "$(release_entry_problems 1.2.6 <<<"$CL_LATER")" ] ||
  p+=$'\n'"the check refuses a later release 1.2.6 with its own entry on top of 1.2.5"
! entry_of 1.2.5 <<<"$CL_LATER" | grep -qF '1.2.6' && grep -qF -- '- Notes.' <<<"$(entry_of 1.2.5 <<<"$CL_LATER" | upgrade_notes)" ||
  p+=$'\n'"the 1.2.5 entry is not read by its version when a later entry is on top"
[ -n "$(release_entry_problems 1.2.4 <<<"$CL_LATER")" ] || p+=$'\n'"the check accepts core/VERSION 1.2.4, below 1.2.5"
[ -n "$(release_entry_problems 1.2.6 <<<$'# Changelog\n\n## 1.2.6 — 2026-12-16\n\n## 1.2.4 — 2026-12-14\n')" ] ||
  p+=$'\n'"the check accepts a changelog without a 1.2.5 entry"
expect "TC-007 CHANGELOG.md has the entry \"## 1.2.5 — <date>\", read by its version, and core/VERSION is at least 1.2.5" "${p#$'\n'}"

p=""
[ -n "$NOTES" ] || p+="the 1.2.5 entry has no ### Upgrade notes"$'\n'
[ -n "$(sentences <<<"$NOTES" | all_of "$WF" 'ranking agent' "$NEG_RUN")" ] ||
  p+="the upgrade notes do not say that in the factory-update workflow the ranking agent does not run"$'\n'
grep -qi 'no priority' <<<"$NOTES" || p+="the upgrade notes do not say that requests without a priority are listed no priority"$'\n'
expect "TC-008 the 1.2.5 entry's upgrade notes say that the workflow does not run the ranking agent and requests are listed no priority" "$p"

p=""
[ -n "$(sentences <<<"$NOTES" | all_of "${LOCAL_ADVICE[@]}")" ] ||
  p+="the upgrade notes do not advise running factory update locally with claude signed in before merging the update"$'\n'
grep -qi 'by hand' <<<"$NOTES" || p+="the upgrade notes do not advise labelling those requests by hand"$'\n'
expect "TC-009 the 1.2.5 entry's upgrade notes advise running factory update locally with claude signed in before the merge, or labelling by hand" "$p"

entry_120() { awk '/^## 1\.2\.0( |$)/ {on = 1; print; next} on && /^## / {exit} on' "$1"; }
EXPECTED_120=$(
  cat <<'EOF'
## 1.2.0 — 2026-12-14

### Upgrade notes

- The update to 1.2.0 migrates the project's issues on GitHub once, with `gh` authenticated: open requests get a MoSCoW priority (`priority:high` becomes `priority:must`, `priority:low` becomes `priority:could`, the others get the priority the ranking agent proposes), `ai-dev` is removed from every issue, and open `type:technical` and `base-bug` issues outside any request become the work of new AI requests. Read the section **Migration to request priorities** of the update's notice and review the proposed priorities, the AI requests opened and the loose issues it lists. When it did not run, `core/docs/UPDATING.md` ("From 1.1 to 1.2") says how to do it by hand.

### Changes

- `factory update` (and the installer) from a version before 1.2.0 migrates the project to request priorities: a request with one MoSCoW label keeps it; `priority:high` and `priority:low` become `priority:must` and `priority:could`; a request with no priority, or both old labels, gets `must`, `should` or `could` from the ranking agent, with a one-line reason; a request with two MoSCoW labels is listed as conflicting. AI requests, use cases and closed issues keep their labels.
- It removes the `ai-dev` label from every issue and pull request; issues in the factory go on by their `factory:<stage>` label, and no run is stopped or launched.
- It opens an AI request (`type:ai-request`, `priority:must` for a base bug, `priority:could` otherwise) for each open `type:technical` or `base-bug` issue that belongs to no open request, and makes the issue its sub-issue.
- The notice, printed and in the update pull request, lists each request with its priority and reason, each AI request opened, the issues `ai-dev` was removed from, and the loose issues for the owner to turn into requests. `--dry-run` lists the plan and changes nothing. Running it again changes nothing it already migrated; a failure on GitHub is listed and never fails the update.
EOF
)
p=""
[ "$(entry_120 CHANGELOG.md)" = "$EXPECTED_120" ] ||
  p=$(printf 'the 1.2.0 entry changed:\n'; diff <(printf '%s\n' "$EXPECTED_120") <(entry_120 CHANGELOG.md))
expect "TC-010 the 1.2.0 entry of CHANGELOG.md is byte-identical to its released text" "$p"
# The entries from 1.2.4 down, compared with the base branch when the checkout has it.
base=""
for ref in main origin/main; do git rev-parse -q --verify "$ref:CHANGELOG.md" >/dev/null 2>&1 && { base=$ref; break; }; done
from_124() { awk '/^## 1\.2\.4( |$)/ {on = 1} on'; }
p=""
if [ -n "$base" ]; then
  [ "$(from_124 <CHANGELOG.md)" = "$(git show "$base:CHANGELOG.md" | from_124)" ] ||
    p=$(printf 'the entries from 1.2.4 down differ from %s:\n' "$base"; diff <(git show "$base:CHANGELOG.md" | from_124) <(from_124 <CHANGELOG.md) | head -20)
  expect "TC-010 the entries from 1.2.4 down are unchanged from $base" "$p"
else
  expect "TC-010 the entries from 1.2.4 down are unchanged (no base branch in this checkout: only the 1.2.0 entry is compared)" ""
fi

p=""
for word in 'factory update' 'claude' 'no priority' 'by hand'; do
  grep -qiF -- "$word" <<<"$(paragraphs <<<"$S")" || p+="the UPDATING.md section does not name: $word"$'\n'
  grep -qiF -- "$word" <<<"$(paragraphs <<<"$ENTRY")" || p+="the 1.2.5 CHANGELOG.md entry does not name: $word"$'\n'
done
expect "TC-011 the UPDATING.md section and the 1.2.5 CHANGELOG.md entry both name factory update, claude, no priority and by hand" "$p"

# ---- #156 (FR-PRIOMIG-023, TS-PRIOMIG-013): ai-dev is removed from issues and pull requests ----
# The catalogue of #156 numbers its cases from TC-001, already used above: the names here start with "#156".
echo "core/docs/UPDATING.md, ai-dev on issues and pull requests (#156, FR-PRIOMIG-023)"
# commands (stdin: markdown): the shell commands of its code blocks, a pipeline continued on the next line joined into one.
commands() {
  awk '/^[[:space:]]*```/ {code = !code; next} code' |
    awk '{ if (buf != "") buf = buf " " $0; else buf = $0 } /[|\\][[:space:]]*$/ {next} {print buf; buf = ""} END {if (buf != "") print buf}'
}
# ai_dev_problems <file>: what the section "From 1.1 to 1.2" of an UPDATING.md lacks for issues and pull requests.
ai_dev_problems() {
  local s text code
  s=$(section_of "$1")
  [ -n "$s" ] || { echo "$1 has no section \"## From 1.1 to 1.2\""; return; }
  text=$(sed -E 's/`//g; s/\*\*//g' <<<"$s")
  code=$(commands <<<"$s")
  [ -n "$(paragraphs <<<"$s" | all_of 'ai-dev' 'removed|remove' 'issues?' 'pull requests?')" ] ||
    echo "no paragraph of the section says that the migration removes ai-dev from issues and pull requests"
  [ -n "$(all_of 'ai-dev' 'issue' 'open' 'closed' <<<"$text")" ] ||
    echo "no line of the section names open and closed issues for ai-dev"
  [ -n "$(all_of 'ai-dev' 'pull request' 'open' 'closed' 'merged' <<<"$text")" ] ||
    echo "no line of the section names open, closed and merged pull requests for ai-dev"
  [ -n "$(all_of 'gh issue list' '--state all' '(-l|--label) ai-dev' 'gh issue edit' '--remove-label ai-dev' <<<"$code")" ] ||
    echo "no by-hand command lists the issues with --state all and removes ai-dev from them"
  [ -n "$(all_of 'gh pr list' '--state all' '(-l|--label) ai-dev' 'gh pr edit' '--remove-label ai-dev' <<<"$code")" ] ||
    echo "no by-hand command lists the pull requests with --state all and removes ai-dev from them"
}
expect "#156 TC-010 the section says ai-dev is removed from issues and pull requests, and its by-hand steps cover open and closed issues and open, closed and merged pull requests" "$(ai_dev_problems "$UPD")"
ISSUES_ONLY=$'# Updating\n\n## From 1.1 to 1.2: migration to request priorities\n\n- **`ai-dev`.** The label is removed from every open or closed issue and every open, closed or merged pull request.\n\n```bash\n# ai-dev, from every issue (open or closed) and every pull request (open, closed or merged)\ngh issue list --state all -l ai-dev --limit 1000 --json number -q \'.[].number\' |\n  xargs -r -I{} gh issue edit {} --remove-label ai-dev\n```\n\n## Next\n\nNothing.'
BOTH="${ISSUES_ONLY/$'remove-label ai-dev\n```'/$'remove-label ai-dev\ngh pr list --state all -l ai-dev --limit 1000 --json number -q \'.[].number\' |\n  xargs -r -I{} gh pr edit {} --remove-label ai-dev\n```'}"
OPEN_PRS="${BOTH/gh pr list --state all/gh pr list}"
p=""
[ -z "$(ai_dev_problems "$(planted both "$BOTH")")" ] || p+="the check refuses a section with both commands: $(ai_dev_problems "$TMP/both.md")"$'\n'
grep -qF 'pull requests with --state all' <<<"$(ai_dev_problems "$(planted issues-only "$ISSUES_ONLY")")" ||
  p+="the check accepts by-hand steps without a pull request command"$'\n'
grep -qF 'pull requests with --state all' <<<"$(ai_dev_problems "$(planted open-prs "$OPEN_PRS")")" ||
  p+="the check accepts a pull request command without --state all"$'\n'
expect "#156 TC-010 the check refuses by-hand steps that leave pull requests out or list only open ones" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
