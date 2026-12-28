#!/usr/bin/env bash
# Factory runs launched only by the supervisor's queue, by dispatch or locally (#92). The workflow files install.sh
# writes are read for their triggers; `factory run` and `factory doctor` run in an installed project against a fake gh
# that answers from one JSON file per issue and logs every call, and a fake claude; then the tree and the documentation
# are searched. The supervisor's side is in supervisor-priority.test.sh and supervisor.test.mjs. Offline: no GitHub,
# no Claude.
set -uo pipefail
unset -v FACTORY_HOME FACTORY_LABEL FACTORY_EVENT
unset -v GITHUB_ACTIONS GITHUB_RUN_ID GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
# shellcheck source=tests/fresh-issue.sh
source "$ROOT/tests/fresh-issue.sh"
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
BIN=$TMP/bin
mkdir -p "$BIN"
G() { git -c user.name=t -c user.email=t@t "$@"; }

# ---- the installed workflows ----
echo "the factory workflow"
WF=$TMP/wf
mkdir -p "$WF"
(cd "$WF" && G init -q -b main && echo base >README.md && G add -A && G commit -q -m init &&
  "$ROOT/install.sh" --from "$ROOT" --target "$WF" --with-github) >"$TMP/wf-install.log" 2>&1
FY=$WF/.github/workflows/factory.yml
triggers() { awk '/^on:/ {on = 1; next} on && /^[^ #]/ {exit} on' "$FY"; } # the on: block
job_if() { awk '/^    if:/ {on = 1; print; next} on && /^    [a-z-]+:/ {exit} on' "$FY"; } # the factory job's if:
p=""
[ -f "$FY" ] || p+="install.sh --with-github wrote no .github/workflows/factory.yml: $(tail -3 "$TMP/wf-install.log")"$'\n'
T=$(triggers)
grep -qE '^  workflow_dispatch:' <<<"$T" || p+="no workflow_dispatch trigger"$'\n'
awk '/^  workflow_dispatch:/ {on = 1; next} on && /^  [a-z_]+:/ {exit} on' <<<"$T" | grep -qE '^ +issue:' ||
  p+="the dispatch has no issue input"$'\n'
grep -qE '^  issue_comment:' <<<"$T" || p+="no issue_comment trigger"$'\n'
! grep -qE '^  issues:' <<<"$T" || p+="an issues trigger is left"$'\n'
! grep -qE 'labeled|unlabeled' <<<"$T" || p+="a label event is left among the triggers: $(grep -E 'labeled' <<<"$T")"$'\n'
expect "TC-001 the installed factory workflow starts on a dispatch with an issue input or a comment, never on a label event" "$p"

I=$(job_if)
p=""
grep -qF "github.event_name == 'workflow_dispatch' ||" <<<"$I" || p+="a dispatch does not start the job on its own: $I"$'\n'
! grep -qE "github\.event\.label|event_name == 'issues'|ai-dev|FACTORY_LABEL" <<<"$I" || p+="the job's if: still reads a label event or the factory label: $I"$'\n'
grep -E '^ +ISSUE:' "$FY" | grep -qF 'inputs.issue' || p+="ISSUE does not come from the dispatch input"$'\n'
grep -qE 'factory"? run "\$ISSUE"' "$FY" || p+="the Factory step does not run factory run \"\$ISSUE\""$'\n'
expect "TC-004 a dispatch with issue=42 runs the job, whatever the labels, and passes 42 to factory run" "$p"

p=""
grep -qF 'github.actor == github.repository_owner' <<<"$I" || p+="the job does not require the owner as actor"$'\n'
grep -qF "'factory:'" <<<"$I" || p+="a comment starts the job on an issue without a factory: label"$'\n'
grep -qF 'factory-hold' <<<"$I" || p+="a comment starts the job on an issue with factory-hold"$'\n'
grep -qF '<!-- agent-factory -->' <<<"$I" || p+="the factory's own comments start the job"$'\n'
grep -qE 'FACTORY_EVENT: \$\{\{ *github\.event_name *\}\}' "$FY" || p+="factory run is not told the event (FACTORY_EVENT)"$'\n'
expect "TC-010 an owner comment starts the job only on an issue with a factory: label and no factory-hold, and factory run knows the event" "$p"

# ---- a project with the factory installed ----
# The fake gh: issue-<n>.json in $FAKE_GH is issue n as `gh issue view --json` gives it, labels.json the names of the
# repository's labels. Every call is logged, one line, to calls; writes succeed and change nothing.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
S=$FAKE_GH
printf '%s\n' "$*" >>"$S/calls"
filter="" prev=""
for a in "$@"; do case $prev in -q|--jq) filter=$a ;; esac; prev=$a; done
out() { if [ -n "$filter" ]; then jq -r "$filter"; else cat; fi; }
if [ "$1" = api ]; then
  case " $* " in
    *" user "*) echo '{"login": "owner"}' | out ;;
    *" -X "*|*" --method "*|*" -f "*|*" -F "*|*" --field "*|*" --raw-field "*|*" --input "*) cat >/dev/null; echo '{"id": 1, "body": ""}' | out ;;
    *) echo '[]' | out ;;
  esac
  exit 0
fi
case "$1 $2" in
  "auth status") ;;
  "repo view") echo '{"nameWithOwner": "o/r", "visibility": "PUBLIC"}' | out ;;
  "issue view")
    [ -f "$S/issue-$3.json" ] || { echo "GraphQL: Could not resolve to an issue or pull request with the number of $3." >&2; exit 1; }
    out <"$S/issue-$3.json" ;;
  "issue comment") cat >>"$S/comments" ;;
  "label list") jq 'map({name: .})' "$S/labels.json" | out ;;
  "secret list") echo '[{"name": "FACTORY_TOKEN"}, {"name": "CLAUDE_CODE_OAUTH_TOKEN"}]' | out ;;
  "variable list"|"run list") echo '[]' | out ;;
  "pr list") [ -n "$filter" ] || echo '[]' ;;
esac
exit 0
EOF
# The fake claude: every agent ends without writing anything, so the first stage's gate fails and the run stops there.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
echo '{"result":"done","permission_denials":[]}'
EOF
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; done
chmod +x "$BIN"/*

GH=$TMP/gh
mkdir -p "$GH"
echo '["factory:small", "factory:tickets", "bug"]' >"$GH/labels.json"
RUN=$TMP/project
git init -q --bare "$TMP/origin.git"
mkdir -p "$RUN/src"
(
  cd "$RUN" || exit 1
  G init -q -b main && echo base >src/base.txt && G add -A && G commit -q -m init
  G remote add origin "$TMP/origin.git" && G push -q origin main
  "$ROOT/install.sh" --from "$ROOT" --target "$RUN" >/dev/null
  cat >.factory/config.sh <<'CONF'
FACTORY_BASE_BRANCH=main
FACTORY_REQUIRED_TOOLS=()
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
project_tests() { :; }
CONF
  G add -A && G commit -q -m factory && G push -q origin main
) >"$TMP/setup.log" 2>&1
export GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com

issue() { # issue <number> <labels, comma-separated> [OPEN|CLOSED]: one issue by the owner
  jq -n --argjson n "$1" --arg l "$2" --arg s "${3:-OPEN}" \
    '{number: $n, title: "Issue \($n)", body: "Do it.", state: $s, author: {login: "owner"}, comments: [],
      labels: ($l | split(",") | map(select(length > 0)) | map({name: .}))}' >"$GH/issue-$1.json"
}
factory_run() { # factory_run <issue> [VAR=value...]: `factory run <issue>`; output in $TMP/run.log, exit status in $TMP/rc
  local n=$1
  shift
  : >"$GH/calls"
  (cd "$RUN" && env -u FACTORY_EVENT -u FACTORY_LABEL "$@" PATH="$BIN:$PATH" FAKE_GH="$GH" FACTORY_TRUSTED_ACTORS=owner \
    FACTORY_LOG_DIR="$TMP/logs" FACTORY_SECURITY=0 .factory/core/bin/factory run "$n" </dev/null >"$TMP/run.log" 2>&1)
  echo $? >"$TMP/rc"
  (cd "$RUN" && git reset -q --hard && git clean -fdq && git switch -q main) >/dev/null 2>&1
}
started() { # the run started on #n: its log names the issue's branch and it set the factory:spec label
  grep -qF "issue #$1, branch ai-dev/issue-$1" "$TMP/run.log" || printf 'the run did not start on #%s:\n%s\n' "$1" "$(tail -5 "$TMP/run.log")"
  grep -qE "^issue edit $1 .*--add-label factory:spec( |$)" "$GH/calls" || printf 'no factory:spec label added to #%s\n' "$1"
}
no_spec_label() { ! grep -qE -- '--add-label factory:spec( |$)' "$GH/calls" || echo "a factory:spec label was added: $(grep -E -- '--add-label factory:' "$GH/calls")"; }
started_nothing() { # a comment on #n started no run: exit 0, no write to GitHub, no branch, and the reason in the log
  [ "$(cat "$TMP/rc")" = 0 ] || printf 'factory run exited with %s:\n%s\n' "$(cat "$TMP/rc")" "$(tail -5 "$TMP/run.log")"
  ! grep -qE '^(issue (edit|comment|create|close)|label create)( |$)' "$GH/calls" ||
    printf 'writes to GitHub:\n%s\n' "$(grep -E '^(issue (edit|comment|create|close)|label create)( |$)' "$GH/calls")"
  [ -z "$(git -C "$RUN" ls-remote --heads origin "ai-dev/issue-$1")" ] || echo "the branch ai-dev/issue-$1 was pushed"
  grep -qF "#$1 is not in the factory" "$TMP/run.log" || printf 'the log does not say #%s is not in the factory:\n%s\n' "$1" "$(tail -5 "$TMP/run.log")"
}

echo "the owner launches one issue on purpose"
ISSUE_NOLABEL=$(fresh_issue)
issue "$ISSUE_NOLABEL" ""
factory_run "$ISSUE_NOLABEL"
p=""
add started "$ISSUE_NOLABEL"
expect "TC-003 factory run $ISSUE_NOLABEL on an issue with no stage label starts a run on #$ISSUE_NOLABEL, which gets factory:spec" "$p"

ISSUE_DISPATCH=$(fresh_issue)
issue "$ISSUE_DISPATCH" ai-dev
factory_run "$ISSUE_DISPATCH" FACTORY_EVENT=workflow_dispatch
p=""
add started "$ISSUE_DISPATCH"
expect "TC-004 a dispatched run (FACTORY_EVENT=workflow_dispatch) of #$ISSUE_DISPATCH, labelled ai-dev only, starts and gets factory:spec" "$p"

# An issue the fake GitHub does not know: a fresh one, never prepared.
ISSUE_UNKNOWN=$(fresh_issue)
factory_run "$ISSUE_UNKNOWN"
p=""
[ "$(cat "$TMP/rc")" != 0 ] || p+="factory run $ISSUE_UNKNOWN on an unknown issue succeeded"$'\n'
add no_spec_label
expect "TC-003 factory run of an unknown issue fails and labels nothing" "$p"

input_problems() { # input_problems <input>: factory run with a bad issue input fails and names it
  factory_run "$1"
  [ "$(cat "$TMP/rc")" != 0 ] || echo "factory run '$1' succeeded"
  grep -qF 'issue must be a number' "$TMP/run.log" || printf "factory run '%s' does not say the issue must be a number:\n%s\n" "$1" "$(tail -5 "$TMP/run.log")"
}
p=""
add input_problems abc
add input_problems ''
expect "TC-004 a dispatch with a missing or non-numeric issue input fails, saying the issue must be a number" "$p"

echo "an owner comment"
ISSUE_ANSWERED=$(fresh_issue)
issue "$ISSUE_ANSWERED" factory:needs-input
factory_run "$ISSUE_ANSWERED" FACTORY_EVENT=issue_comment
p=""
add started "$ISSUE_ANSWERED"
expect "TC-010 an owner comment on #$ISSUE_ANSWERED at factory:needs-input resumes its run" "$p"

ISSUE_SMALL_STAGE=$(fresh_issue)
issue "$ISSUE_SMALL_STAGE" factory:small,factory:spec
factory_run "$ISSUE_SMALL_STAGE" FACTORY_EVENT=issue_comment
p=""
add started "$ISSUE_SMALL_STAGE"
expect "TC-010 a comment on #$ISSUE_SMALL_STAGE with factory:small and a stage label resumes it: factory:small is the owner's, the stage label counts" "$p"

ISSUE_HOLD=$(fresh_issue)
issue "$ISSUE_HOLD" factory:needs-input,factory-hold
factory_run "$ISSUE_HOLD" FACTORY_EVENT=issue_comment
p=""
add started_nothing "$ISSUE_HOLD"
expect "TC-010 a comment on #$ISSUE_HOLD, at factory:needs-input but on hold, starts no run" "$p"

ISSUE_CLOSED=$(fresh_issue)
issue "$ISSUE_CLOSED" factory:needs-input CLOSED
factory_run "$ISSUE_CLOSED" FACTORY_EVENT=issue_comment
p=""
add started_nothing "$ISSUE_CLOSED"
expect "TC-010 a comment on closed #$ISSUE_CLOSED starts no run" "$p"

ISSUE_AIDEV=$(fresh_issue)
issue "$ISSUE_AIDEV" ai-dev
factory_run "$ISSUE_AIDEV" FACTORY_EVENT=issue_comment
p=""
add started_nothing "$ISSUE_AIDEV"
expect "TC-011 an owner comment on #$ISSUE_AIDEV, labelled ai-dev only, starts no run and changes no label" "$p"

ISSUE_NOLABEL_COMMENT=$(fresh_issue)
issue "$ISSUE_NOLABEL_COMMENT" ""
factory_run "$ISSUE_NOLABEL_COMMENT" FACTORY_EVENT=issue_comment
p=""
add started_nothing "$ISSUE_NOLABEL_COMMENT"
expect "TC-011 an owner comment on #$ISSUE_NOLABEL_COMMENT, with no label, starts no run" "$p"

ISSUE_SMALL=$(fresh_issue)
issue "$ISSUE_SMALL" factory:small
factory_run "$ISSUE_SMALL" FACTORY_EVENT=issue_comment
p=""
add started_nothing "$ISSUE_SMALL"
expect "TC-011 a comment on #$ISSUE_SMALL with factory:small only starts no run: factory:small is not a stage label" "$p"

ISSUE_LOOKALIKE=$(fresh_issue)
issue "$ISSUE_LOOKALIKE" factory-spec
factory_run "$ISSUE_LOOKALIKE" FACTORY_EVENT=issue_comment
p=""
add started_nothing "$ISSUE_LOOKALIKE"
expect "TC-011 a comment on #$ISSUE_LOOKALIKE labelled factory-spec, a lookalike of a stage label, starts no run" "$p"

echo "factory doctor"
doctor() { # doctor <name>: factory doctor in the project; output in $TMP/doctor-<name>.log, prints its exit status
  local rc=0
  (cd "$RUN" && env PATH="$BIN:$PATH" FAKE_GH="$GH" .factory/core/bin/factory doctor) >"$TMP/doctor-$1.log" 2>&1 || rc=$?
  echo "$rc"
}
about_label() { # the doctor's lines about the factory label
  grep -nE 'FACTORY_LABEL|(^|[^a-z])foo([^a-z]|$)|factory label|label ai-dev' "$TMP/doctor-$1.log" | sed "s/^/doctor ($1): /"
}
cp "$RUN/.factory/config.sh" "$TMP/config.sh"
echo 'FACTORY_LABEL=foo' >>"$RUN/.factory/config.sh"
rc_with=$(doctor with)
cp "$TMP/config.sh" "$RUN/.factory/config.sh"
rc_without=$(doctor without)
p=""
add about_label with
add about_label without
[ "$rc_with" = "$rc_without" ] || p+="the doctor exits with $rc_with with FACTORY_LABEL=foo, $rc_without without it"$'\n'
expect "TC-020 factory doctor says nothing about the factory label or FACTORY_LABEL, and exits the same with FACTORY_LABEL=foo" "$p"

# ---- the tree and the documentation ----
echo "FACTORY_LABEL is gone"
p=$(grep -rnF FACTORY_LABEL core skills templates tools examples install.sh 2>/dev/null)
expect "TC-021 core/, skills/, templates/ (the installed workflows and config templates), tools/, examples/ and install.sh never mention FACTORY_LABEL" "$p"

p=""
for f in templates/config.sh templates/config.example.sh examples/*/config.sh templates/github/workflows/*.yml; do
  ! grep -qE 'FACTORY_LABEL|ai-dev([^/]|$)' "$f" || p+="$f: $(grep -nE 'FACTORY_LABEL|ai-dev([^/]|$)' "$f" | head -3)"$'\n'
done
expect "TC-021 no configuration template, example or installed workflow sets FACTORY_LABEL or the ai-dev label" "$p"

# Documents a stage may edit, except the index of the specifications (which describe the removal) and the changelog.
DOCS=(README.md)
for f in docs/*.md; do [ "$f" = docs/FUNCTIONAL_SPECIFICATIONS.md ] || DOCS+=("$f"); done
SOURCES=$(git ls-files core skills templates)
# A line that tells the owner to add a label to start the factory: adding, putting or labelling with ai-dev or "the
# factory label", ai-dev or the factory label that starts something, or "label an issue and". The branch
# ai-dev/issue-<n> and the pull request title ai-dev #<n> are left out; a match next to a negation (no longer, never,
# nothing, avoid...) says the opposite.
LABEL_START='.{0,15}((add|apply|put|label)[^.]{0,40}(ai-dev|factory label)|(ai-dev|factory label)[^.]{0,30}start|label an issue,? and)[^.]{0,40}'
NEGATION="(^|[^a-z])(no|not|never|nothing|longer|without|avoid|ignored?|ignores|removed?|gone)([^a-z]|$)|n['’]t([^a-z]|$)"
label_start_lines() { # label_start_lines <file>...
  local f
  for f in "$@"; do
    [ -f "$f" ] || continue
    sed -E 's#ai-dev/issue-##g; s/ai-dev #//g' "$f" | grep -noiE "$LABEL_START" | grep -viE "$NEGATION" | sed "s|^|$f:|"
  done
}
# shellcheck disable=SC2086 # one path per word
p=$(grep -nF FACTORY_LABEL "${DOCS[@]}" $SOURCES 2>/dev/null)
expect "TC-024 README.md, docs/*.md, core/, skills/ and templates/ never mention FACTORY_LABEL" "$p"
# shellcheck disable=SC2086
p=$(label_start_lines "${DOCS[@]}" $SOURCES)
expect "TC-024 README.md, docs/*.md, core/ (prompts included), skills/ and templates/ never tell the owner to add a label to start a run" "$p"

echo "the documentation describes the launches"
# launch_doc_problems <file>: what the file lacks of the ways to launch and to resume
launch_doc_problems() {
  local f=$1
  [ -f "$f" ] || { echo "$f: not found"; return; }
  grep -qiE "supervisor.{0,2}s queue|queue of the supervisor" "$f" || echo "$f does not mention the supervisor's queue"
  grep -qiE 'dispatch' "$f" || echo "$f does not mention a dispatch of the factory workflow"
  grep -qE 'factory run (<[a-z]+>|[0-9]+)' "$f" || echo "$f does not mention factory run <n>"
  if grep -qi 'resum' "$f"; then
    grep -iE 'resum' "$f" | grep -iE 'comment' | grep -qiE 'in the factory|stage label' ||
      echo "$f describes resuming but does not say that an owner comment on an issue in the factory resumes it"
  fi
}
for f in core/docs/WORKFLOW.md docs/OPERATING.md docs/GITHUB.md docs/CONFIGURATION.md README.md templates/agents-block.md; do
  p=$(launch_doc_problems "$f")
  expect "TC-023 $f describes launching by the supervisor's queue, by dispatch and by factory run <n>, and resuming by a comment" "$p"
done

echo "the changelog"
# The entry belongs to the first release after 0.16.0: the sections above "## 0.16.0".
new=$(awk '/^## 0\.16\.0( |$)/ {exit} /^## / {on = 1} on' CHANGELOG.md)
p=""
[ -n "$new" ] || p+="CHANGELOG.md has no section above ## 0.16.0"$'\n'
grep -qiE 'queue' <<<"$new" || p+="the new section does not mention the supervisor's queue"$'\n'
grep -qiE 'dispatch' <<<"$new" || p+="the new section does not mention a dispatch"$'\n'
grep -qF 'factory run' <<<"$new" || p+="the new section does not mention factory run"$'\n'
grep -F 'FACTORY_LABEL' <<<"$new" | grep -iE 'remov|gone|no longer' >/dev/null || p+="the new section does not say that FACTORY_LABEL is removed"$'\n'
expect "TC-025 CHANGELOG.md has an entry above 0.16.0: runs launch from the queue, a dispatch or factory run, and FACTORY_LABEL is removed" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
