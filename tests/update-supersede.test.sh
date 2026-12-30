#!/usr/bin/env bash
# A newer release's update closes the outdated update pull requests (#209). When the factory-update workflow opens or
# refreshes the update pull request of a release, it closes the open update pull requests of older releases that hold
# only the factory's update commit, with their notices, each after one "Superseded by" comment; it keeps open those
# that hold the owner's commits and names them in the new notice; it deletes no branch.
# Offline: the workflow's run: blocks are taken from templates/github/workflows/factory-update.yml and run with
# `bash -e`, as GitHub runs them, in a fresh clone of a bare origin with real branches, against a stub `factory` and a
# fake GitHub: a stub gh that keeps pull requests (head, labels, commit subjects, state, body) and issues (title,
# labels, state, body) in a JSON file, records each comment and close on them, and writes every call to the request
# log. The reader of the workflow file (wf.mjs) is the one of tests/update-ref.test.sh.
set -uo pipefail
unset -v FACTORY_HOME FACTORY_REPO_URL GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
unset -v REF TAG BASE FACTORY_GIT_NAME FACTORY_GIT_EMAIL FACTORY_UPDATES GITHUB_OUTPUT RUNNER_TEMP PR HOLD ISSUE
unset -v FAKE_CHECK FAKE_NOTES FAKE_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
# shellcheck disable=SC2001 # indents every line
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"${problems%$'\n'}"; fi; }
acc() { local -n _to=$1; shift; local o; o=$("$@"); [ -z "$o" ] || _to+="$o"$'\n'; } # acc <var> <cmd...>: adds what cmd prints

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
UPD=templates/github/workflows/factory-update.yml
MERGE='Merge (FACTORY_UPDATES=auto)'
G() { git -c user.name=t -c user.email=t@t "$@"; }

# ---- the reader of the workflow file, from tests/update-ref.test.sh ----
WF=$WORK/wf.mjs
awk -v start="cat >\"\$WF\" <<'EOF'" 'index($0, start) == 1 { f = 1; next } f && $0 == "EOF" { exit } f' tests/update-ref.test.sh >"$WF"
if ! grep -q "case 'stepif'" "$WF" || ! grep -q "case 'jobif'" "$WF"; then
  echo "could not take the workflow reader (wf.mjs) from tests/update-ref.test.sh"
  exit 1
fi
wf() { node "$WF" "$@"; }
wf_ctx() { env -i PATH="$PATH" "$@"; } # wf_ctx [VAR=value...] node ...: an expression context with only these values

# sentence <file> <pattern>...: exit 0 when one sentence of the file matches every pattern (case-insensitive)
SENTENCE_JS=$WORK/sentence.mjs
cat >"$SENTENCE_JS" <<'EOF'
import { readFileSync } from 'node:fs';
const [file, ...pats] = process.argv.slice(2);
const text = readFileSync(file, 'utf8').replace(/\s+/g, ' ');
const found = text.split(/(?<=[.!?])\s+(?=[A-Z`*(])/).some((s) => pats.every((p) => new RegExp(p, 'i').test(s)));
process.exit(found ? 0 : 1);
EOF
sentence() { node "$SENTENCE_JS" "$@"; }

# ---- the fake GitHub, the stub factory and sleep ----
BIN=$WORK/bin
mkdir -p "$BIN"
: >"$WORK/gitconfig"
# The fake GitHub: pull requests and issues in $GHSTATE/state.json, every call in $REQLOG. A comment or a close on a
# pull request or issue is added to its "events" ("comment:<text>", "close", "close --delete-branch", "merge"); a new
# pull request takes the number next_pr (50), a new issue next_issue (51); `gh pr checks` fails when checks_fail.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
printf 'gh %s\n' "$*" >>"$REQLOG"
S=$GHSTATE/state.json
upd() { jq "$@" "$S" >"$S.tmp" && mv "$S.tmp" "$S"; }
what="${1:-} ${2:-}"
shift 2 || set --
num="" head="" state=open label="" search="" json="" jqx="" body="" hasbody="" title="" comment="" del=""
while [ $# -gt 0 ]; do
  case $1 in
    --*=*) set -- "${1%%=*}" "${1#*=}" "${@:2}"; continue ;;
    -H | --head) head=$2; shift ;;
    -s | --state) state=$2; shift ;;
    -l | --label) label=$2; shift ;;
    -S | --search) search=$2; shift ;;
    --json) json=$2; shift ;;
    -q | --jq) jqx=$2; shift ;;
    -b | --body) body=$2; hasbody=1; shift ;;
    -F | --body-file) body=$(cat -- "$2"); hasbody=1; shift ;;
    -t | --title) title=$2; shift ;;
    -c | --comment) comment=$2; shift ;;
    -d | --delete-branch) del=1 ;;
    -B | --base | -L | --limit | -r | --reason | -R | --repo | --color | --description | -i | --interval | --add-label | --remove-label) shift ;;
    -*) ;;
    *) [ -n "$num" ] || num=$1 ;;
  esac
  shift
done
num=${num##*/}
num=${num#\#}
out() { if [ -n "$jqx" ]; then jq -r "($jqx) | select(. != null)"; else cat; fi; }
known() { # known <prs|issues>: the number names an item of that kind, or gh fails as GitHub does
  [[ $num =~ ^[0-9]+$ ]] && jq -e --arg k "$1" --argjson n "$num" 'any(.[$k][]; .number == $n)' "$S" >/dev/null ||
    { echo "GraphQL: Could not resolve to an issue or pull request with the number of $num." >&2; exit 1; }
}
event() { upd --arg k "$1" --argjson n "$num" --arg e "$2" '(.[$k][] | select(.number == $n) | .events) += [$e]'; }
setf() { upd --arg k "$1" --argjson n "$num" --arg f "$2" --arg v "$3" '(.[$k][] | select(.number == $n))[$f] = $v'; }
state_is='($s == "all" or ($s == "open" and .state == "OPEN") or ($s == "closed" and .state != "OPEN") or ($s == "merged" and .state == "MERGED"))'
case $what in
  "pr list")
    jq --arg h "$head" --arg s "$state" --arg l "$label" "[.prs | sort_by(-.number)[] | select(\$h == \"\" or .headRefName == \$h)
      | select($state_is) | select(\$l == \"\" or (.labels | index(\$l) != null))
      | {number, title, state, headRefName, body, labels: (.labels | map({name: .})),
         mergedAt: (if .state == \"MERGED\" then \"2026-12-01T00:00:00Z\" else null end)}]" "$S" | out ;;
  "pr view")
    known prs
    jq --argjson n "$num" 'first(.prs[] | select(.number == $n)) | {number, title, state, headRefName, body,
      labels: (.labels | map({name: .})), commits: [.commits[] | {messageHeadline: ., messageBody: "", oid: "0000000"}]}' "$S" | out ;;
  "pr create")
    upd --arg h "$head" --arg t "$title" --arg l "$label" --arg b "$body" '.prs += [{number: .next_pr, headRefName: $h,
      title: $t, state: "OPEN", body: $b, labels: ([$l] - [""]), commits: [], events: []}] | .next_pr += 1'
    echo "https://github.com/o/r/pull/$(jq '.next_pr - 1' "$S")" ;;
  "pr edit") known prs; [ -z "$hasbody" ] || setf prs body "$body" ;;
  "pr comment") known prs; event prs "comment:$body" ;;
  "pr close")
    known prs
    [ -z "$comment" ] || event prs "comment:$comment"
    event prs "close${del:+ --delete-branch}"
    setf prs state CLOSED ;;
  "pr merge") known prs; event prs merge; setf prs state MERGED ;;
  "pr checks")
    fail=$(jq -r '.checks_fail' "$S")
    if [ -n "$json" ]; then
      if [ "$fail" = true ]; then echo '[{"name":"ci","state":"FAILURE"}]'; else echo '[]'; fi | out
    elif [ "$fail" = true ]; then
      echo "ci	fail"; exit 1
    fi ;;
  "issue list")
    phrase=$(sed -n 's/^[^"]*"\([^"]*\)".*$/\1/p' <<<"$search")
    jq --arg s "$state" --arg l "$label" --arg p "$phrase" "[.issues | sort_by(-.number)[] | select($state_is)
      | select(\$l == \"\" or (.labels | index(\$l) != null))
      | select(\$p == \"\" or (.title | ascii_downcase | contains(\$p | ascii_downcase)))
      | {number, title, state, body, labels: (.labels | map({name: .}))}]" "$S" | out ;;
  "issue view")
    known issues
    jq --argjson n "$num" 'first(.issues[] | select(.number == $n)) | {number, title, state, body, labels: (.labels | map({name: .}))}' "$S" | out ;;
  "issue create")
    upd --arg t "$title" --arg l "$label" --arg b "$body" '.issues += [{number: .next_issue, title: $t, state: "OPEN",
      body: $b, labels: ([$l] - [""]), events: []}] | .next_issue += 1'
    echo "https://github.com/o/r/issues/$(jq '.next_issue - 1' "$S")" ;;
  "issue edit") known issues; [ -z "$hasbody" ] || setf issues body "$body" ;;
  "issue comment") known issues; event issues "comment:$body" ;;
  "issue close")
    known issues
    [ -z "$comment" ] || event issues "comment:$comment"
    event issues close
    setf issues state CLOSED ;;
esac
exit 0
EOF
printf '#!/usr/bin/env bash\nexit 0\n' >"$BIN/sleep"
chmod +x "$BIN/gh" "$BIN/sleep"

# Stands in for `factory update` in the projects: --check prints $FAKE_CHECK (default: available v1.3.4); an update
# changes one file and writes the summary, with upgrade notes when FAKE_NOTES is set, followed by the file
# FAKE_SUMMARY when it is set (the release notes of a summary, as `factory update --summary` writes them).
cat >"$WORK/factory" <<'EOF'
#!/usr/bin/env bash
s="" ref="" check=""
while [ $# -gt 0 ]; do case $1 in --summary) s=$2; shift ;; --ref) ref=$2; shift ;; --check) check=1 ;; esac; shift; done
if [ -n "$check" ]; then echo "${FAKE_CHECK:-available v1.3.4}"; exit 0; fi
echo "$ref" >.factory/updated.txt
{
  printf 'Updates the agent factory from **v1.3.1** to **%s** (fixture), with `factory update`.\n' "$ref"
  [ -z "${FAKE_NOTES:-}" ] || printf '\n#### Upgrade notes\n\n- Act on this before merging.\n'
  [ -z "${FAKE_SUMMARY:-}" ] || cat -- "$FAKE_SUMMARY"
} >"$s"
EOF

wf run "$UPD" Check >"$WORK/check.sh"
wf run "$UPD" Update >"$WORK/update.sh"
wf run "$UPD" "$MERGE" >"$WORK/merge.sh"

# ---- fixtures ----
F2='chore(factory): update the agent factory to v1.3.2'
F3='chore(factory): update the agent factory to v1.3.3'
F4='chore(factory): update the agent factory to v1.3.4'
F9='chore(factory): update the agent factory to v1.3.9'
OWN='fix: my local tweak'
N2='Agent factory v1.3.2 is available'
N3='Agent factory v1.3.3 is available'
N4='Agent factory v1.3.4 is available'
SUP='Superseded by the update to v1.3.4: #50, #51'
HOLD10='#10 holds your changes: carry them over to this branch or close it'
HOLD20='#20 holds your changes: carry them over to this branch or close it'

mkpr() { # mkpr <number> <head> <OPEN|CLOSED|MERGED> <labels,...> <commit subject>...: a pull request, as JSON
  local n=$1 h=$2 s=$3 l=$4
  shift 4
  jq -cn --argjson n "$n" --arg h "$h" --arg s "$s" --arg l "$l" '{number: $n, headRefName: $h, state: $s,
    title: ("Update the agent factory to " + ($h | sub("^.*-"; ""))), body: "", events: [],
    labels: ($l | split(",") | map(select(. != ""))), commits: $ARGS.positional}' --args "$@"
}
mkissue() { # mkissue <number> <OPEN|CLOSED> <labels,...> <title> [body]: an issue, as JSON
  jq -cn --argjson n "$1" --arg s "$2" --arg l "$3" --arg t "$4" --arg b "${5:-}" '{number: $n, state: $s, title: $t,
    body: $b, events: [], labels: ($l | split(",") | map(select(. != "")))}'
}
ghstate() { # ghstate <item json>...: the fake GitHub holding these pull requests and issues
  jq -cn '[$ARGS.positional[] | fromjson] | {prs: map(select(has("headRefName"))), issues: map(select(has("headRefName") | not))}' --args "$@"
}

SN=0
scenario() { # scenario <state json> [old tag...]: a new fake GitHub with this state; an origin with main and factory/update-<tag>
  SN=$((SN + 1))
  SD=$WORK/s$SN
  ORIGIN=$SD/origin.git
  GHSTATE=$SD/gh
  REQLOG=$SD/requests
  mkdir -p "$GHSTATE" "$SD/seed/.factory/core/bin"
  jq '{next_pr: 50, next_issue: 51, checks_fail: false} + .' <<<"$1" >"$GHSTATE/state.json"
  : >"$REQLOG"
  cp "$WORK/factory" "$SD/seed/.factory/core/bin/factory"
  chmod +x "$SD/seed/.factory/core/bin/factory"
  echo base >"$SD/seed/README.md"
  {
    git init -q --bare -b main "$ORIGIN" &&git -C "$SD/seed" init -q -b main && G -C "$SD/seed" add -A &&
      G -C "$SD/seed" commit -q -m install && git -C "$SD/seed" push -q "$ORIGIN" main
    local t
    for t in "${@:2}"; do git -C "$SD/seed" push -q "$ORIGIN" "main:refs/heads/factory/update-$t"; done
  } >/dev/null 2>&1
}
fresh() { # a fresh checkout of the origin, as each run of the workflow starts with
  rm -rf "$SD/project" "$SD/rt"
  mkdir -p "$SD/rt"
  : >"$SD/ghout"
  : >"$SD/out"
  git clone -q "$ORIGIN" "$SD/project" >/dev/null 2>&1
}
in_step() { # in_step <check|update|merge> [VAR=value...]: that step's run: block, as GitHub runs it; status in RC
  local script=$1
  shift
  RC=0
  (cd "$SD/project" && env PATH="$BIN:$PATH" GHSTATE="$GHSTATE" REQLOG="$REQLOG" GIT_CONFIG_GLOBAL="$WORK/gitconfig" \
    GIT_CONFIG_NOSYSTEM=1 GITHUB_OUTPUT="$SD/ghout" RUNNER_TEMP="$SD/rt" "$@" bash -e "$WORK/$script.sh") >>"$SD/out" 2>&1 </dev/null || RC=$?
}
out_of() { sed -n "s/^$1=//p" "$SD/ghout" | tail -n 1; } # out_of <key>: what the steps wrote to GITHUB_OUTPUT
run_update() { # run_update [VAR=value...]: the Update step for v1.3.4 (TAG=... overrides) in a fresh checkout
  fresh
  in_step update TAG=v1.3.4 BASE=main FACTORY_UPDATES= "$@"
}
run_workflow() { # run_workflow <FACTORY_UPDATES> [VAR=value...]: Check, then Update and Merge when their if: lets them run
  local fu=$1 st tag pr
  shift
  fresh
  in_step check "$@"
  st=$(out_of state)
  tag=$(out_of tag)
  [ "$(wf_ctx OUT_CHECK_STATE="$st" node "$WF" stepif "$UPD" Update 2>&1)" = run ] || return 0
  in_step update TAG="$tag" BASE=main FACTORY_UPDATES="$fu" "$@"
  [ "$RC" = 0 ] || return 0
  pr=$(out_of pr)
  [ "$(wf_ctx VAR_FACTORY_UPDATES="$fu" OUT_UPDATE_PR="$pr" node "$WF" stepif "$UPD" "$MERGE" 2>&1)" = run ] || return 0
  in_step merge PR="$pr" HOLD="$(out_of hold)" ISSUE="$(out_of issue)" "$@"
}

# ---- what the fake GitHub holds after a run ----
field() { jq -r --arg k "$1s" --argjson n "$2" "first(.[\$k][] | select(.number == \$n)) | $3" "$GHSTATE/state.json" 2>/dev/null; }
events() { jq -c --arg k "$1s" --argjson n "$2" 'first(.[$k][] | select(.number == $n)) | .events' "$GHSTATE/state.json" 2>/dev/null; }
step_ok() { [ "$RC" = 0 ] || printf 'the step failed (%s): %s\n' "$RC" "$(tail -n 5 "$SD/out")"; }
superseded() { # superseded <pr|issue> <n> [comment]: closed after exactly one comment, the "Superseded by" one
  local c=${3:-$SUP} e s
  e=$(events "$1" "$2")
  s=$(field "$1" "$2" .state)
  [ "$e" = "[\"comment:$c\",\"close\"]" ] && [ "$s" = CLOSED ] ||
    printf '%s #%s is %s with the events %s, not closed after the one comment "%s"\n' "$1" "$2" "$s" "$e" "$c"
}
untouched() { # untouched <pr|issue> <n>: still open, never commented or closed
  local e s
  e=$(events "$1" "$2")
  s=$(field "$1" "$2" .state)
  [ "$e" = "[]" ] && [ "$s" = OPEN ] || printf '%s #%s is %s with the events %s, not open and untouched\n' "$1" "$2" "$s" "$e"
}
new_open() { # the pull request #50 and the notice #51 of v1.3.4 are open, never closed or commented as superseded
  [ "$(field pr 50 .state)/$(field pr 50 .headRefName)" = OPEN/factory/update-v1.3.4 ] ||
    echo "pr #50 is $(field pr 50 .state) on $(field pr 50 .headRefName), not open on factory/update-v1.3.4"
  [ "$(field issue 51 .state)/$(field issue 51 .title)" = "OPEN/$N4" ] ||
    echo "issue #51 is $(field issue 51 .state), titled $(field issue 51 .title), not the open notice of v1.3.4"
  grep -qE '^gh (pr|issue) close (#)?5[01]( |$)' "$REQLOG" && echo "#50 or #51 was closed: $(grep -E '^gh (pr|issue) close' "$REQLOG")"
  [ "$(events pr 50)$(events issue 51)" = "[][]" ] || echo "#50 or #51 got events: $(events pr 50) $(events issue 51)"
}
notice_body() { field issue 51 .body; }
notice_has() { # notice_has <line>: the notice #51 holds the line
  notice_body | grep -qF -- "$1" || printf 'the notice #51 does not say "%s": %s\n' "$1" "$(notice_body | head -n 3)"
}
held_lines() { notice_body | grep -c 'holds your changes'; } # the number of "holds your changes" lines in the notice #51
branch_kept() { # branch_kept <tag>: origin still has factory/update-<tag>
  [ -n "$(git ls-remote --heads "$ORIGIN" "refs/heads/factory/update-$1")" ] || echo "the branch factory/update-$1 is gone from origin"
}
no_branch_deleted() {
  grep -E -- '--delete-branch|^gh pr close.* -d( |$)|^gh api .*DELETE.*refs' "$REQLOG" | sed 's/^/a call deletes a branch: /'
}
nothing_closed() { # no gh call closes or comments anything
  grep -E '^gh (pr|issue) (close|comment)' "$REQLOG" | sed 's/^/a call closes or comments: /'
}

ONE_OUTDATED=$(ghstate "$(mkpr 20 factory/update-v1.3.3 OPEN factory-update "$F3")" "$(mkissue 21 OPEN factory-update "$N3")")
TWO_OUTDATED=$(ghstate "$(mkpr 10 factory/update-v1.3.2 OPEN factory-update "$F2")" "$(mkissue 11 OPEN factory-update "$N2")" \
  "$(mkpr 20 factory/update-v1.3.3 OPEN factory-update "$F3" "$F3")" "$(mkissue 21 OPEN factory-update "$N3")")
MIXED=$(ghstate "$(mkpr 10 factory/update-v1.3.2 OPEN factory-update "$F2")" "$(mkissue 11 OPEN factory-update "$N2")" \
  "$(mkpr 20 factory/update-v1.3.3 OPEN factory-update "$F3" "$OWN")" "$(mkissue 21 OPEN factory-update "$N3")")

# ---- closing the outdated update pull requests ----
echo "outdated update pull requests with only the factory's commit are closed"
scenario "$ONE_OUTDATED" v1.3.3
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
acc p superseded pr 20
acc p superseded issue 21
expect "TC-001 the factory-only PR #20 of v1.3.3 and its notice #21 are closed, each after the one comment 'Superseded by the update to v1.3.4: #50, #51'" "$p"
p=""
acc p branch_kept v1.3.3
acc p no_branch_deleted
expect "TC-001 the branch factory/update-v1.3.3 still exists in origin and no call deletes a branch" "$p"
p=""
acc p new_open
expect "TC-001 the PR #50 and the notice #51 of v1.3.4 are open" "$p"

scenario "$TWO_OUTDATED" v1.3.2 v1.3.3
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
for i in "pr 10" "issue 11" "pr 20" "issue 21"; do
  # shellcheck disable=SC2086 # kind and number
  acc p superseded $i
done
expect "TC-002 the outdated PRs #10 (v1.3.2) and #20 (v1.3.3, two factory commits) and their notices #11, #21 are each closed after one 'Superseded' comment" "$p"

scenario "$(ghstate "$(mkpr 30 factory/update-v1.3.9 OPEN factory-update "$F9")")" v1.3.9
run_update FACTORY_UPDATES=pr TAG=v1.3.10
p=""
acc p step_ok
acc p superseded pr 30 'Superseded by the update to v1.3.10: #50, #51'
expect "TC-003 the update to v1.3.10 closes the factory-only PR #30 of v1.3.9 (releases compared as numbers)" "$p"

echo "outdated update pull requests with the owner's commits stay open"
kept_case() { # kept_case <commit subject>...: PR #20 of v1.3.3 with these commits and its notice #21; the update to v1.3.4 runs
  scenario "$(ghstate "$(mkpr 20 factory/update-v1.3.3 OPEN factory-update "$@")" "$(mkissue 21 OPEN factory-update "$N3")")" v1.3.3
  run_update FACTORY_UPDATES=pr
}
kept_case "$F3" "$OWN"
p=""
acc p step_ok
acc p untouched pr 20
acc p untouched issue 21
expect "TC-004 the PR #20 of v1.3.3 with the owner's commit 'fix: my local tweak' and its notice #21 stay open, uncommented" "$p"
p=""
acc p notice_has "$HOLD20"
expect "TC-004 the notice #51 of v1.3.4 says '#20 holds your changes: carry them over to this branch or close it'" "$p"

p=""
CASES=("$OWN|$F3" "$F3|$OWN|$F3" "$F3|Merge branch 'main' into factory/update-v1.3.3" "$F3|$F4")
for c in "${CASES[@]}"; do
  IFS='|' read -ra subjects <<<"$c"
  kept_case "${subjects[@]}"
  q=""
  acc q step_ok
  acc q untouched pr 20
  acc q untouched issue 21
  acc q notice_has "$HOLD20"
  [ -z "$q" ] || p+="with the commits '$c': $q"
done
expect "TC-004 the owner's commit first, between factory commits, a merge commit or the subject of another tag keeps #20 and #21 open and named in the notice" "$p"

scenario "$MIXED" v1.3.2 v1.3.3
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
acc p superseded pr 10
acc p superseded issue 11
acc p untouched pr 20
acc p untouched issue 21
expect "TC-005 of v1.3.2 (factory only) and v1.3.3 (owner's commit), #10 and #11 are closed and commented, #20 and #21 stay open, uncommented" "$p"
p=""
acc p notice_has "$HOLD20"
notice_body | grep -qF -- '#10 holds' && p+="the notice #51 names the closed #10: $(notice_body | grep -F '#10 holds')"$'\n'
expect "TC-005 the notice #51 names #20 as holding your changes, and not #10" "$p"

scenario "$(ghstate "$(mkpr 10 factory/update-v1.3.2 OPEN factory-update "$F2" "$OWN")" "$(mkissue 11 OPEN factory-update "$N2")" \
  "$(mkpr 20 factory/update-v1.3.3 OPEN factory-update "$OWN")" "$(mkissue 21 OPEN factory-update "$N3")")" v1.3.2 v1.3.3
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
[ "$(held_lines)" = 2 ] || p+="the notice #51 has $(held_lines) 'holds your changes' lines, not 2"$'\n'
acc p notice_has "$HOLD10"
acc p notice_has "$HOLD20"
expect "TC-006 with #10 and #20 both holding the owner's commits, the notice #51 has exactly their two 'holds your changes' lines" "$p"

OLD_NOTICE=$'Review the pull request and merge it.\n\n'"$HOLD20"$'\n\nUpdates the agent factory from **v1.3.1** to **v1.3.4**.\n'
scenario "$(ghstate "$(mkpr 50 factory/update-v1.3.4 OPEN factory-update "$F4")" "$(mkissue 51 OPEN factory-update "$N4" "$OLD_NOTICE")" \
  "$(mkpr 20 factory/update-v1.3.3 CLOSED factory-update "$F3" "$OWN")")" v1.3.3
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
[ "$(held_lines)" = 0 ] || p+="the notice #51 still has $(held_lines) 'holds your changes' lines: $(notice_body | grep 'holds your changes')"$'\n'
expect "TC-007 a later run for v1.3.4, after the owner closed #20, rewrites the notice #51 without its 'holds your changes' line" "$p"

scenario "$(ghstate "$(mkpr 50 factory/update-v1.3.4 OPEN factory-update "$F4")" "$(mkissue 51 OPEN factory-update "$N4" "$OLD_NOTICE")" \
  "$(mkpr 20 factory/update-v1.3.3 OPEN factory-update "$F3" "$OWN")")" v1.3.3
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
[ "$(held_lines)" = 1 ] || p+="the notice #51 has $(held_lines) 'holds your changes' lines, not 1"$'\n'
acc p notice_has "$HOLD20"
expect "TC-007 a later run for v1.3.4 with #20 still holding the owner's commit keeps its line in the notice #51 exactly once" "$p"

echo "a notice that is not open"
scenario "$(ghstate "$(mkpr 20 factory/update-v1.3.3 OPEN factory-update "$F3")" "$(mkissue 21 CLOSED factory-update "$N3")")" v1.3.3
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
acc p superseded pr 20
[ "$(events issue 21)" = "[]" ] || p+="the closed notice #21 got the events $(events issue 21)"$'\n'
grep -qE '^gh issue (close|comment)' "$REQLOG" && p+="an issue was closed or commented: $(grep -E '^gh issue (close|comment)' "$REQLOG")"$'\n'
expect "TC-008 with its notice #21 already closed, #20 is closed with one comment and no issue is closed or commented" "$p"

scenario "$(ghstate "$(mkpr 20 factory/update-v1.3.3 OPEN factory-update "$F3")")" v1.3.3
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
acc p superseded pr 20
grep -qE '^gh issue (close|comment)' "$REQLOG" && p+="an issue was closed or commented: $(grep -E '^gh issue (close|comment)' "$REQLOG")"$'\n'
expect "TC-008 with no notice for v1.3.3, #20 is closed with one comment and no issue is closed or commented" "$p"

echo "nothing else is closed"
scenario "$(ghstate "$(mkpr 50 factory/update-v1.3.4 OPEN factory-update "$F4")" "$(mkissue 51 OPEN factory-update "$N4" 'old notice')")"
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
acc p new_open
grep -q 'Superseded' "$REQLOG" && p+="a call mentions Superseded: $(grep 'Superseded' "$REQLOG")"$'\n'
expect "TC-009 a repeated run for v1.3.4 leaves its own PR #50 and notice #51 open, never commented as superseded" "$p"
p=""
field pr 50 .body | grep -qF 'Closes #51' || p+="the body of #50 was not refreshed: $(field pr 50 .body)"$'\n'
notice_body | grep -qF 'Updates the agent factory from' || p+="the body of #51 was not refreshed: $(notice_body)"$'\n'
expect "TC-009 the repeated run refreshes the bodies of #50 and #51" "$p"

scenario "$(ghstate)"
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
acc p nothing_closed
[ "$(held_lines)" = 0 ] || p+="the notice #51 has $(held_lines) 'holds your changes' lines"$'\n'
expect "TC-010 with no outdated update PR, nothing is closed or commented and the notice #51 has no 'holds your changes' line" "$p"

scenario "$(ghstate "$(mkpr 20 factory/update-v1.3.3 OPEN factory-update "$F3")" "$(mkissue 21 OPEN factory-update "$N3")" \
  "$(mkpr 61 factory/update-v1.3.3 OPEN "" "$F3")" \
  "$(mkpr 62 feature/update-v1.3.3 OPEN factory-update "$F3")" \
  "$(mkpr 63 factory/update-v1.3.5 OPEN factory-update 'chore(factory): update the agent factory to v1.3.5')" \
  "$(mkpr 64 factory/update-v1.3.4 OPEN factory-update "$F4")" \
  "$(mkissue 71 OPEN "" "$N3")" \
  "$(mkissue 72 OPEN factory-update 'Something else')" \
  "$(mkissue 73 OPEN factory-update "Re: $N3")")" v1.3.3 v1.3.5
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
for i in "pr 61" "pr 62" "pr 63" "pr 64" "issue 71" "issue 72" "issue 73"; do
  # shellcheck disable=SC2086 # kind and number
  acc p untouched $i
done
expect "TC-011 a PR without the label, a feature/ head, a newer v1.3.5, the v1.3.4 PR refreshed, an unlabelled notice title and other titles stay untouched" "$p"
p=""
acc p superseded pr 20 'Superseded by the update to v1.3.4: #64, #51'
acc p superseded issue 21 'Superseded by the update to v1.3.4: #64, #51'
expect "TC-011 among them, the outdated #20 and its labelled notice #21 (exact title) are closed" "$p"

echo "a run that opens no pull request closes nothing"
scenario "$ONE_OUTDATED" v1.3.3
run_workflow pr FAKE_CHECK="up-to-date v1.3.3"
p=""
acc p untouched pr 20
acc p untouched issue 21
acc p nothing_closed
expect "TC-012 with no release newer than the installed one, #20 and #21 stay open and uncommented" "$p"

scenario "$(jq -c '.prs += [{number: 45, headRefName: "factory/update-v1.3.4", state: "CLOSED", title: "Update the agent factory to v1.3.4",
  body: "", events: [], labels: ["factory-update"], commits: []}]' <<<"$ONE_OUTDATED")" v1.3.3
run_workflow pr
p=""
acc p step_ok
acc p untouched pr 20
acc p untouched issue 21
acc p nothing_closed
expect "TC-012 when the v1.3.4 PR was declined (closed unmerged), #20 and #21 stay open and uncommented" "$p"

r=$(wf_ctx CTX_EVENT=schedule CTX_OWNER=acme CTX_ACTOR=acme VAR_FACTORY_UPDATES=off node "$WF" jobif "$UPD" update 2>&1)
expect "TC-012 with FACTORY_UPDATES=off the update job does not run, so nothing is closed" "$([ "$r" = skip ] || echo "the job's if: gives $r")"

echo "FACTORY_UPDATES, held updates and the automatic merge"
p=""
for fu in "" pr auto; do
  scenario "$ONE_OUTDATED" v1.3.3
  run_update FACTORY_UPDATES="$fu"
  q=""
  acc q step_ok
  acc q superseded pr 20
  acc q superseded issue 21
  [ -z "$q" ] || p+="FACTORY_UPDATES='$fu': $q"
done
expect "TC-013 with FACTORY_UPDATES unset, pr or auto, #20 and #21 are closed with one comment each" "$p"

scenario "$ONE_OUTDATED" v1.3.3
run_update FACTORY_UPDATES=auto FAKE_NOTES=1
p=""
acc p step_ok
[ -n "$(out_of hold)" ] || p+="the fixture's update is not held (no hold output)"$'\n'
acc p superseded pr 20
acc p superseded issue 21
expect "TC-014 with FACTORY_UPDATES=auto and the v1.3.4 update held for upgrade notes, #20 and #21 are still closed and commented" "$p"

scenario "$(jq -c '.checks_fail = true' <<<"$ONE_OUTDATED")" v1.3.3
run_workflow auto
p=""
[ "$RC" != 0 ] || p+="the Merge step did not fail on the failing checks"$'\n'
[ "$(field pr 50 .state)" = OPEN ] || p+="the PR #50 is $(field pr 50 .state), not left open"$'\n'
acc p superseded pr 20
acc p superseded issue 21
expect "TC-014 when the automatic merge fails on its checks, #20 and #21 stay closed with one comment each, not reopened or commented again" "$p"

echo "branches are kept"
p=""
scenario "$ONE_OUTDATED" v1.3.3
run_update FACTORY_UPDATES=pr
acc p branch_kept v1.3.3
acc p no_branch_deleted
scenario "$TWO_OUTDATED" v1.3.2 v1.3.3
run_update FACTORY_UPDATES=pr
acc p branch_kept v1.3.2
acc p branch_kept v1.3.3
acc p no_branch_deleted
scenario "$MIXED" v1.3.2 v1.3.3
run_update FACTORY_UPDATES=pr
acc p branch_kept v1.3.2
acc p branch_kept v1.3.3
acc p no_branch_deleted
expect "TC-015 every factory/update-<old> branch, of closed and kept PRs alike, still exists in origin; no call deletes a branch" "$p"

scenario "$ONE_OUTDATED" v1.3.3
run_update FACTORY_UPDATES=pr
run_update FACTORY_UPDATES=pr
p=""
acc p step_ok
acc p superseded pr 20
acc p superseded issue 21
expect "TC-016 a second run for v1.3.4 does not comment #20 and #21 again: one 'Superseded' comment each" "$p"

# ---- only upgrade notes hold an automatic update (#253) ----
echo "optional notes never hold an automatic update; upgrade notes do (#253)"
# Release notes of summaries, as `factory update --summary` writes them for an update from 1.6.0 to 1.8.0.
OPT_ONLY=$WORK/notes-opt.md
cat >"$OPT_ONLY" <<'EOF'

## Release notes

### 1.8.0 — 2027-01-03

#### Optional notes

- Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries.

### Changes

- Third change.

### 1.7.0 — 2027-01-02

#### Optional notes

- O1 may be set.

### Changes

- Second change.
EOF
UP_OLDEST=$WORK/notes-up-oldest.md
cat >"$UP_OLDEST" <<'EOF'

## Release notes

### 1.8.0 — 2027-01-03

#### Optional notes

- O2 is worth a try.

### Changes

- Third change.

### 1.7.0 — 2027-01-02

#### Upgrade notes

- Give `FACTORY_TOKEN` the Actions permission.

#### Optional notes

- O1 may be set.

### Changes

- Second change.
EOF
UP_NEWEST=$WORK/notes-up-newest.md
cat >"$UP_NEWEST" <<'EOF'

## Release notes

### 1.8.0 — 2027-01-03

#### Upgrade notes

- Give `FACTORY_TOKEN` the Actions permission.

### Changes

- Third change.

### 1.7.0 — 2027-01-02

#### Optional notes

- O1 may be set.

### Changes

- Second change.
EOF
PUBLISHED=$WORK/notes-published.md
cat >"$PUBLISHED" <<'EOF'

## Release notes

### 1.8.0 — 2027-01-03

#### Upgrade notes

- Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries.

### Changes

- Third change.
EOF
OPT_HAND=$WORK/notes-opt-hand.md
# shellcheck disable=SC2016 # the backticks are Markdown
{ cat "$OPT_ONLY"; printf '\n## To merge by hand\n\nThese files conflict:\n\n- `.factory/core/prompts/spec.md.factory-new`\n\n'; } >"$OPT_HAND"
NO_NOTES=$WORK/notes-none.md
printf '\n## Release notes\n\n### 1.8.0 — 2027-01-03\n\n### Changes\n\n- Third change.\n' >"$NO_NOTES"

DECISION='**Your decision is needed:**'
plan_line() { notice_body | head -n 1; } # the first line of the notice #51: what it asks of the owner
merged() { # the PR #50 was merged by the workflow
  grep -qE '^gh pr merge 50( |$)' "$REQLOG" && [ "$(field pr 50 .state)" = MERGED ] ||
    printf 'the PR #50 is %s and gh pr merge 50 was %s\n' "$(field pr 50 .state)" "$(grep -qE '^gh pr merge' "$REQLOG" && echo called || echo 'not called')"
}
not_merged() { # the PR #50 stays open, and no merge was asked for
  grep -E '^gh pr merge' "$REQLOG" | sed 's/^/a merge was called: /'
  [ "$(field pr 50 .state)" = OPEN ] || echo "the PR #50 is $(field pr 50 .state), not left open"
}
held_for_notes() { # the notice #51 asks the owner for a decision because a release has upgrade notes
  local l
  l=$(plan_line)
  [[ $l == "$DECISION"* ]] || echo "the notice #51 does not start with '$DECISION': $l"
  grep -qi 'upgrade notes' <<<"$l" || echo "the notice #51 does not give upgrade notes as the reason: $l"
}

scenario "$(ghstate)"
run_workflow auto FAKE_SUMMARY="$NO_NOTES"
NOTHING_NEEDED=$(plan_line)

p=""
for f in "$UP_OLDEST" "$UP_NEWEST"; do
  scenario "$(ghstate)"
  run_workflow auto FAKE_SUMMARY="$f"
  q=""
  acc q not_merged
  acc q held_for_notes
  [ -z "$q" ] || p+="with $(basename "$f"): $q"
done
expect "#253 TC-011 with auto, upgrade notes in 1.7.0 (the oldest) or in 1.8.0 (the newest) hold the update: not merged, the notice asks for a decision on upgrade notes" "$p"

scenario "$(ghstate)"
run_workflow auto FAKE_SUMMARY="$OPT_ONLY"
p=""
acc p merged
expect "#253 TC-012 with auto, an update whose versions have only optional notes, checks passing, is merged" "$p"
p=""
l=$(plan_line)
[[ $l == "Nothing needs you"* ]] || p+="the notice #51 does not say that nothing needs the owner: $l"$'\n'
[ "$l" = "$NOTHING_NEEDED" ] || p+="the notice #51 says [$l], not what an update without notes says [$NOTHING_NEEDED]"$'\n'
notice_body | grep -qF "$DECISION" && p+="the notice #51 says '$DECISION'"$'\n'
acc p notice_has '#### Optional notes'
# shellcheck disable=SC2016 # the backticks are Markdown
acc p notice_has '- Optional: `FACTORY_LOG_ATTEMPTS` tunes the retries.'
expect "#253 TC-012 its notice says nothing needs the owner, as without notes, and shows the optional notes under their heading" "$p"

scenario "$(ghstate)"
run_workflow auto FAKE_SUMMARY="$OPT_HAND"
p=""
acc p not_merged
[[ $(plan_line) == "$DECISION"*"merge by hand"* ]] || p+="the notice #51 does not ask a decision on the files to merge by hand: $(plan_line)"$'\n'
expect "#253 TC-013 with auto and only optional notes, a file left to merge by hand still holds the update" "$p"

scenario "$(jq -c '.checks_fail = true' <<<"$(ghstate)")"
run_workflow auto FAKE_SUMMARY="$OPT_ONLY"
p=""
acc p not_merged
events issue 51 | grep -qF "Your decision is needed" || p+="the notice #51 got no comment asking a decision: $(events issue 51)"$'\n'
expect "#253 TC-013 with auto and only optional notes, failing checks still hold the update and ask the owner for a decision" "$p"

scenario "$(ghstate)"
run_workflow auto FAKE_SUMMARY="$PUBLISHED"
p=""
acc p not_merged
acc p held_for_notes
expect "#253 TC-014 a published Upgrade notes section holding only optional advice still holds the update with auto" "$p"

p=""
for fu in pr ""; do
  for f in "$OPT_ONLY" "$NO_NOTES"; do
    scenario "$(ghstate)"
    run_workflow "$fu" FAKE_SUMMARY="$f"
    q=""
    acc q not_merged
    [ -z "$q" ] || p+="FACTORY_UPDATES='$fu', $(basename "$f"): $q"
  done
done
expect "#253 TC-015 with FACTORY_UPDATES=pr or unset, an update with only optional notes or no notes is never merged" "$p"

# ---- the documentation ----
echo "the documentation"
awk '/^## Update through a pull request/ { f = 1; print; next } f && /^## / { exit } f' core/docs/UPDATING.md >"$WORK/section.md"
p=""
[ -s "$WORK/section.md" ] || p+="core/docs/UPDATING.md has no section 'Update through a pull request'"$'\n'
wf para "$WORK/section.md" 'clos' '(older|outdated|previous)' 'only[^.]*commit' 'notice' 'Superseded by' \
  '(keeps?|kept|leaves?|left|stays?)' '(your|owner)' '(new[^.]*notice|names?|lists?)' 'branch' 'delet' ||
  p+="no paragraph of the section 'Update through a pull request' says that the older update PRs with only the factory's commit are closed with their notices and a 'Superseded by' comment, those with the owner's commits kept and named in the new notice, and no branch deleted"$'\n'
expect "TC-017 UPDATING.md, section Update through a pull request, describes closing the outdated update PRs, keeping the owner's and deleting no branch" "$p"

awk '/^#/ { sub(/^# ?/, ""); print; next } { exit }' "$UPD" >"$WORK/header.txt"
p=""
sentence "$WORK/header.txt" 'clos' '(older|outdated|previous)' 'pull request' '(notice|issue)' 'only[^.]*commit' \
  '(keeps?|kept|leaves?|left)' 'branch' 'delet' ||
  p+="no sentence of the header comment of $UPD says that it closes the older update PRs and notices that hold only its commit, keeps those with the owner's commits and deletes no branch"$'\n'
expect "TC-018 the header comment of factory-update.yml says in one sentence that it closes the outdated update PRs and notices, keeps the owner's, deletes no branch" "$p"

CL_SENTENCE="The factory-update workflow closes the outdated update pull requests and their notices when it opens a newer release's, unless they hold your changes."
p=""
holders=()
for f in CHANGELOG.md changelog.d/*.md; do
  [ -f "$f" ] && [ "$f" != changelog.d/README.md ] && grep -qF -- "$CL_SENTENCE" "$f" && holders+=("$f")
done
[ "${#holders[@]}" = 1 ] || p+="the sentence is in ${#holders[@]} files of CHANGELOG.md and changelog.d/, not exactly one: ${holders[*]}"$'\n'
for f in "${holders[@]}"; do
  [ "$f" = CHANGELOG.md ] || { o=$(tools/release.sh check "$f" 2>&1) || p+="$o"$'\n'; }
done
expect "TC-019 exactly one changelog entry, in a well-formed fragment or CHANGELOG.md, says the workflow closes the outdated update PRs unless they hold your changes" "$p"

echo "the existing checks of the workflow"
RC=0
bash tests/update-ref.test.sh >"$WORK/update-ref.out" 2>&1 || RC=$?
expect "TC-020 tests/update-ref.test.sh (no \${{ }} in a run: block, the Update step as GitHub runs it) still passes on the changed workflow" \
  "$([ "$RC" = 0 ] || grep -A3 'FAIL' "$WORK/update-ref.out" | head -n 20)"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
