#!/usr/bin/env bash
# An environment stop checked on the base branch (#214): a stage's blocked.md with Category: environment makes the
# factory run the base check (the suite on the base branch, in a separate worktree). Failing there, the issue waits
# for a base bug; passing, or when it cannot run, the stop stays blocked-env for the supervisor's repair. The real
# handle_blocked, base_suite and wait_for_base_fix of core/bin/factory.sh run against a local git repository (its
# origin/main the base branch) and a fake GitHub that keeps issues, labels and comments and logs every call; supervisor
# passes and full factory runs use the same fake GitHub. Then the documentation checks. Offline: no GitHub, no Claude.
set -uo pipefail
unset -v FACTORY_HOME FACTORY_LABEL FACTORY_EVENT
unset -v GITHUB_ACTIONS GITHUB_RUN_ID GITHUB_SERVER_URL GITHUB_REPOSITORY GITHUB_STEP_SUMMARY

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }
p=""
add() { local o; o=$("$@"); [ -z "$o" ] || p+="$o"$'\n'; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
# shellcheck source=tests/fresh-issue.sh
source "$ROOT/tests/fresh-issue.sh"
BIN=$TMP/bin
mkdir -p "$BIN"
G() { git -c user.name=t -c user.email=t@t "$@"; }

# ---- the fake GitHub ----
# State in $FAKE_GH: issues.json ([{number, title, body, labels: [names], state, parent, linked, author, createdAt,
# comments: [{author, body, createdAt}]}]), labels.json ([{name, color, description}]), next (the next issue number,
# 200 at first), runs.json (factory runs). Every call is logged, one line, to calls. Like GitHub, creating or editing
# an issue with a label that does not exist fails. The file refuse-create-work makes the creation of any issue but an
# AI request fail.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
S=$FAKE_GH
I=$S/issues.json L=$S/labels.json
all="$*"
printf '%s\n' "${all//$'\n'/\\n}" >>"$S/calls"
fail() { echo "$1" >&2; exit 1; }
refused() { [ -e "$S/refuse-$1" ]; }
put() { jq "$@" "$I" >"$I.tmp" && mv "$I.tmp" "$I"; }
exists() { jq -e --argjson n "$1" 'any(.[]; .number == $n)' "$I" >/dev/null 2>&1; }
label_exists() { jq -e --arg n "$1" 'any(.[]; .name == $n)' "$L" >/dev/null; }
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
VIEW='{number, title, body, state, createdAt, labels: (.labels | map({name: .})), author: {login: .author},
  comments: (.comments // [] | map({author: {login: .author}, body, createdAt}))}'
pick() {
  local f=$1 q=$2 out
  out=$(cat)
  [ -z "$f" ] || out=$(jq --arg f "$f" 'def keep: with_entries(select(.key as $k | $f | split(",") | index($k))); if type == "array" then map(keep) else keep end' <<<"$out")
  if [ -n "$q" ]; then jq -r "$q" <<<"$out"; else printf '%s\n' "$out"; fi
}

if [ "$1" = api ]; then
  shift
  method="" path="" body="" has_body=0 filter="" fields=()
  while [ $# -gt 0 ]; do
    case $1 in
      -X|--method) method=$2; shift ;;
      -F|-f|--field|--raw-field)
        case $2 in
          body=@-) body=$(cat); has_body=1 ;;
          body=*) body=${2#body=}; has_body=1 ;;
          *) fields+=("$2") ;;
        esac
        shift ;;
      --input) if [ "$2" = - ]; then body=$(jq -r '.body // ""'); else body=$(jq -r '.body // ""' "$2"); fi; has_body=1; shift ;;
      -q|--jq) filter=$2; shift ;;
      -H|--header|--hostname) shift ;;
      -*) ;;
      *) [ -n "$path" ] || path=${1#/} ;;
    esac
    shift
  done
  [ -n "$method" ] || { if [ "$has_body" = 1 ] || [ ${#fields[@]} -gt 0 ]; then method=POST; else method=GET; fi; }
  out='{}'
  path=${path%%\?*}
  if [ "$path" = user ]; then out='{"login": "owner"}'
  elif [[ $path =~ /labels/([^/]+)$ ]]; then
    lname=${BASH_REMATCH[1]//%3A/:}
    lname=${lname//%3a/:}
    label_exists "$lname" || fail 'gh: Not Found (HTTP 404)'
    out=$(jq -c --arg n "$lname" '.[] | select(.name == $n) | {name, color, description}' "$L")
  elif [[ $path =~ issues/([0-9]+)/parent$ ]]; then
    n=${BASH_REMATCH[1]}
    par=$(jq --argjson n "$n" '[.[] | select(.number == $n) | .parent][0] // empty' "$I")
    [ -n "$par" ] || fail 'gh: Not Found (HTTP 404)'
    out="{\"number\": $par}"
  elif [[ $path =~ issues/([0-9]+)/sub_issues$ ]]; then
    n=${BASH_REMATCH[1]}
    if [ "$method" = GET ]; then
      out=$(jq -c --argjson n "$n" '[.[] | select(.parent == $n)] | sort_by(.linked // .number) | map({number, id: (1000000 + .number)})' "$I")
    else
      id=""
      for f in "${fields[@]}"; do [[ $f != sub_issue_id=* ]] || id=${f#sub_issue_id=}; done
      child=$((id - 1000000))
      exists "$child" || fail 'gh: Not Found (HTTP 404)'
      seq=$(( $(cat "$S/linkseq" 2>/dev/null || echo 100000) + 1 )); echo "$seq" >"$S/linkseq"
      put --argjson c "$child" --argjson p "$n" --argjson s "$seq" 'map(if .number == $c then .parent = $p | .linked = $s else . end)'
    fi
  elif [[ $path =~ issues/([0-9]+)/comments$ ]]; then
    n=${BASH_REMATCH[1]}
    if [ "$method" = GET ]; then
      out=$(jq -c --argjson n "$n" '[.[] | select(.number == $n) | .comments // [] | to_entries[] |
        {id: (.key + 1 + $n * 1000), user: {login: .value.author}, body: .value.body, created_at: .value.createdAt}]' "$I")
    else
      put --argjson n "$n" --arg b "$body" --arg t "$(now)" 'map(if .number == $n then .comments += [{author: "owner", body: $b, createdAt: $t}] else . end)'
      out=$(jq -cn --argjson n "$n" '{id: ($n * 1000 + 999)}')
    fi
  elif [[ $path =~ issues/comments/[0-9]+$ ]]; then out='{}'
  elif [[ $path =~ issues/[0-9]+/events$ ]]; then out='[]'
  elif [[ $path =~ issues/[0-9]+/dependencies/blocked_by$ ]]; then out='[]'
  elif [[ $path =~ issues/([0-9]+)$ ]]; then
    n=${BASH_REMATCH[1]}
    exists "$n" || fail 'gh: Not Found (HTTP 404)'
    out=$(jq -c --argjson n "$n" '.[] | select(.number == $n) | {id: (1000000 + .number), number, state: (.state | ascii_downcase)}' "$I")
  fi
  if [ -n "$filter" ]; then jq -r "$filter" <<<"$out"; else printf '%s\n' "$out"; fi
  exit 0
fi

sub="$1 $2"
shift 2
num=""
if [[ ${1:-} =~ ^[0-9]+$ ]]; then num=$1; shift; fi
title="" body="" has_body=0 jsonf="" filter="" state=open labels=() removes=() name="${num:-}" color="" desc="" force=0 search=""
if [ "$sub" = "label create" ]; then name=$1; shift; fi
while [ $# -gt 0 ]; do
  case $1 in
    -t|--title) title=$2; shift ;;
    -b|--body) body=$2; has_body=1; shift ;;
    -F|--body-file) if [ "$2" = - ]; then body=$(cat); else body=$(cat "$2"); fi; has_body=1; shift ;;
    -l|--label|--add-label) IFS=, read -ra ls <<<"$2"; labels+=("${ls[@]}"); shift ;;
    --remove-label) IFS=, read -ra ls <<<"$2"; removes+=("${ls[@]}"); shift ;;
    --json) jsonf=$2; shift ;;
    -q|--jq) filter=$2; shift ;;
    -s|--state) state=$2; shift ;;
    -c|--color) color=$2; shift ;;
    -d|--description) desc=$2; shift ;;
    -f|--force) force=1 ;;
    -S|--search) search=$2; shift ;;
    -R|--repo|-L|--limit|--comment|--workflow|--head|--base|--match-head-commit) shift ;;
  esac
  shift
done
labels_json() { if [ $# -gt 0 ]; then printf '%s\n' "$@" | jq -R . | jq -sc .; else echo '[]'; fi; }
check_labels() { local l; for l in "$@"; do label_exists "$l" || fail "could not add label: '$l' not found"; done; }

case $sub in
  "repo view") if [ -n "$filter" ]; then echo o/r; else echo '{"nameWithOwner": "o/r"}'; fi ;;
  "label list")
    jq -c --arg s "$search" '[.[] | select(.name | ascii_downcase | contains($s | ascii_downcase)) | {name, color, description}]' "$L" |
      pick "$jsonf" "$filter" ;;
  "label create")
    if label_exists "$name"; then
      [ "$force" = 1 ] || fail "label with name \"$name\" already exists; use \`--force\` to update its color and description"
      jq --arg n "$name" --arg c "$color" --arg d "$desc" 'map(if .name == $n then .color = $c | .description = $d else . end)' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    else
      jq --arg n "$name" --arg c "$color" --arg d "$desc" '. + [{name: $n, color: $c, description: $d}]' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    fi ;;
  "issue create")
    if ! printf '%s\n' "${labels[@]}" | grep -qx 'type:ai-request'; then
      refused create-work && fail 'gh: HTTP 502 (refused by the test)'
    fi
    check_labels "${labels[@]}"
    n=$(cat "$S/next" 2>/dev/null || echo 200); echo $((n + 1)) >"$S/next"
    put --argjson n "$n" --arg t "$title" --arg b "$body" --argjson l "$(labels_json "${labels[@]}")" --arg at "$(now)" \
      '. + [{number: $n, title: $t, body: $b, labels: $l, state: "OPEN", parent: null, author: "owner", createdAt: $at, comments: []}]'
    echo "https://github.com/o/r/issues/$n" ;;
  "issue edit")
    exists "$num" || fail "could not resolve to an issue with the number of $num"
    check_labels "${labels[@]}"
    put --argjson n "$num" --argjson a "$(labels_json "${labels[@]}")" --argjson r "$(labels_json "${removes[@]}")" \
      'map(if .number == $n then .labels = ((.labels + $a | unique) - $r) else . end)'
    [ -z "$title" ] || put --argjson n "$num" --arg t "$title" 'map(if .number == $n then .title = $t else . end)'
    [ "$has_body" = 0 ] || put --argjson n "$num" --arg b "$body" 'map(if .number == $n then .body = $b else . end)' ;;
  "issue view")
    exists "$num" || fail "could not resolve to an issue with the number of $num"
    jq -c --argjson n "$num" ".[] | select(.number == \$n) | $VIEW" "$I" | pick "$jsonf" "$filter" ;;
  "issue list")
    jq -c --arg s "$state" --argjson l "$(labels_json "${labels[@]}")" \
      "[.[] | select(\$s == \"all\" or (.state | ascii_downcase) == \$s) | select(. as \$i | all(\$l[]; . as \$x | \$i.labels | index(\$x))) | $VIEW]" "$I" |
      pick "$jsonf" "$filter" ;;
  "issue comment")
    exists "$num" || fail "could not resolve to an issue with the number of $num"
    put --argjson n "$num" --arg b "$body" --arg t "$(now)" 'map(if .number == $n then .comments += [{author: "owner", body: $b, createdAt: $t}] else . end)' ;;
  "issue close") put --argjson n "$num" 'map(if .number == $n then .state = "CLOSED" else . end)' ;;
  "run list") cat "$S/runs.json" 2>/dev/null || echo '[]' ;;
  "run view") echo '{"jobs": []}' ;;
  "pr list") [ -n "$filter" ] || echo '[]' ;;
  "pr create") echo "https://github.com/o/r/pull/61" ;;
  "pr view") echo OPEN ;;
esac
exit 0
EOF
# The fake claude. In a full run it logs each stage agent it plays to $FAKE_GH/agents. The developer reports an
# environment problem, unless $FAKE_GH/env-fixed exists: then it writes the code.
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
for a in "$@"; do
  if [ "$a" = --json-schema ]; then
    cat >/dev/null
    [ -f "$FAKE_GH/ranking.json" ] || { echo 'ranking agent down' >&2; exit 1; }
    cat "$FAKE_GH/ranking.json"
    exit 0
  fi
done
prompt=${2:-}
change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
for s in "Functional specifier" "Use-case writer" "Test designer" "Technical specifier" "Test author" "Developer"; do
  if grep -qF "## $s" <<<"$prompt"; then echo "$s" >>"$FAKE_GH/agents"; break; fi
done
case "$prompt" in
  *"## Developer"*)
    if [ -e "$FAKE_GH/env-fixed" ]; then
      mkdir -p src && echo implemented >src/cart.txt
    else
      printf 'Category: environment\nTwo tests fail, not my change: tests/cart.test.sh.\n' >"$change/blocked.md"
      echo '{"result":"blocked","permission_denials":[]}'
      exit 0
    fi ;;
esac
cat .factory-probe 2>/dev/null
echo '{"result":"done","permission_denials":[]}'
EOF
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; done
chmod +x "$BIN"/*

GH=""
new_github() { # a fresh fake GitHub, with a fresh state of the change at stage implement
  GH=$(mktemp -d "$TMP/gh.XXXXXX")
  echo '[]' >"$GH/issues.json"
  echo '[{"name": "ai-dev", "color": "0E8A16", "description": ""}]' >"$GH/labels.json"
  : >"$GH/calls"
  mkdir -p "$GH/change" "$GH/marks"
  echo '{"issue": 140, "stage": "implement", "round": 0}' >"$GH/state.json"
}
# gh_issue <number> <labels, comma-separated> [OPEN|CLOSED] [parent] [title] [body]: one issue of the owner
gh_issue() {
  local par=${4:-null}
  jq --argjson n "$1" --arg l "$2" --arg s "${3:-OPEN}" --argjson p "$par" --arg t "${5:-Issue $1}" --arg b "${6:-}" \
    '. + [{number: $n, title: $t, body: $b, labels: ($l | split(",") | map(select(length > 0))), state: $s, parent: $p,
      author: "owner", createdAt: "2026-11-01T00:00:00Z", comments: []}]' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
}
close_issue() { jq --argjson n "$1" 'map(if .number == $n then .state = "CLOSED" else . end)' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"; }
labels_of() { jq -r --arg n "$1" '.[] | select((.number | tostring) == $n) | .labels | sort | join(",")' "$GH/issues.json"; }
parent_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .parent // "-"' "$GH/issues.json"; }
base_bugs() { jq -r '[.[] | select(.labels | index("base-bug")) | .number] | join(" ")' "$GH/issues.json"; }
open_base_bugs() { jq -r '[.[] | select(.state == "OPEN" and (.labels | index("base-bug"))) | .number] | join(" ")' "$GH/issues.json"; }
ai_requests() { jq -r '[.[] | select(.labels | index("type:ai-request")) | .number] | join(" ")' "$GH/issues.json"; }
creations() { grep -cE '^issue create ' "$GH/calls"; }
comments_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .comments[] | .body' "$GH/issues.json"; }
# stop_comment <issue>: the body of the last stop comment; stop_marker_of <issue>: its stop marker (JSON)
stop_comment() {
  jq -r --argjson n "$1" '[.[] | select(.number == $n) | .comments[] | .body | select(test("<!-- factory-stop "))] | last // ""' "$GH/issues.json"
}
stop_marker_of() { stop_comment "$1" | sed -nE 's/.*<!-- factory-stop (\{.*\}) -->.*/\1/p' | tail -1; }
stop_reason() { stop_marker_of "$1" | jq -r '.reason // empty' 2>/dev/null; }
stop_waits() { stop_marker_of "$1" | jq -r '.waiting_on // empty' 2>/dev/null; }
repair_comments() { comments_of "$1" | grep -c '"action":"repair"'; }
relaunch_comments() { comments_of "$1" | grep -cE '"action":"relaunch","reason":"base-bug"'; }
marks() { find "$GH/marks" -type f -printf '%f\n' | sort | tr '\n' ' ' | sed 's/ $//'; }
is() { [ "$2" = "$3" ] || printf '%s: %s, expected %s\n' "$1" "${2:-(nothing)}" "${3:-(nothing)}"; }
has() { grep -qiE -- "$3" <<<"$2" || printf '%s does not match /%s/:\n%s\n' "$1" "$3" "$2"; }
hasnt() { ! grep -qiE -- "$3" <<<"$2" || printf '%s matches /%s/:\n%s\n' "$1" "$3" "$2"; }

# ---- the base branch ----
# One repository: tests/suite.sh is the whole suite of a project without components; agent/tests/run.sh and
# server/tests/run.sh are the suites of the two components of a monorepo. Each suite records the directory it ran
# in as $FAKE_GH/marks/<suite>, then passes or fails as the base branch says (base_is).
REPO_DIR=$TMP/repo
mkdir -p "$REPO_DIR/tests" "$REPO_DIR/agent/tests" "$REPO_DIR/server/tests"
suite_script() { # suite_script <name> <pass|fail>
  # shellcheck disable=SC2016 # $FAKE_GH is expanded by the suite when it runs
  printf '#!/bin/sh\npwd >"$FAKE_GH/marks/%s"\n' "$1"
  if [ "$2" = fail ]; then printf 'echo "FAILED tests/cart.test.sh"\nexit 1\n'; else printf 'echo "all tests pass"\n'; fi
}
base_is() { # base_is <whole> <agent> <server>: each suite's verdict on main (pass|fail), committed as origin/main
  suite_script whole "$1" >"$REPO_DIR/tests/suite.sh"
  suite_script agent "$2" >"$REPO_DIR/agent/tests/run.sh"
  suite_script server "$3" >"$REPO_DIR/server/tests/run.sh"
  (cd "$REPO_DIR" && G add -A && { G diff --cached --quiet || G commit -q -m "suites: $*"; } && git update-ref refs/remotes/origin/main HEAD)
}
(cd "$REPO_DIR" && G init -q -b main && echo base >README.md && G add -A && G commit -q -m init)
base_is fail fail pass
FLAT=$TMP/home-flat MONO=$TMP/home-mono
mkdir -p "$FLAT" "$MONO"
cat >"$FLAT/config.sh" <<'EOF'
FACTORY_BASE_BRANCH=main
project_setup() { [ ! -e "$FAKE_GH/setup-fails" ] || { echo "SETUP-FAILS"; return 1; }; }
project_tests() { sh tests/suite.sh; }
EOF
cat >"$MONO/config.sh" <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_COMPONENTS=("agent=agent/" "server=server/")
component_agent() { project_tests() { sh agent/tests/run.sh; }; }
component_server() { project_tests() { sh server/tests/run.sh; }; }
EOF

# ---- the factory's code, run against the fake GitHub ----
# Every function and every literal setting of core/bin/factory.sh, without its top-level run. The stop for the owner is
# the real one; two boundaries of a run are replaced: checkpoint (a commit and a push) and the progress comment do
# nothing.
FUNCS=$TMP/factory-functions.sh
FN_RE='^[a-z_][a-z0-9_]*\(\) *\{'
ASSIGN_RE='^[A-Z_][A-Z0-9_]*=("[^"$`]*"|'"'"'[^'"'"']*'"'"')[[:space:]]*(#.*)?$'
extract_functions() { # extract_functions <script>: its functions (a function ends where bash can parse it) and literal settings
  local line chunk="" infn=0
  while IFS= read -r line || [ -n "$line" ]; do
    if [ "$infn" = 1 ]; then
      chunk+=$line$'\n'
      if [[ $line == '}'* ]] && bash -n <<<"$chunk" 2>/dev/null; then printf '%s' "$chunk"; chunk="" infn=0; fi
    elif [[ $line =~ $FN_RE ]]; then
      if bash -n <<<"$line" 2>/dev/null; then printf '%s\n' "$line"; else chunk=$line$'\n' infn=1; fi
    elif [[ $line =~ $ASSIGN_RE ]]; then
      printf '%s\n' "$line"
    fi
  done <"$1"
}
extract_functions core/bin/factory.sh >"$FUNCS"
bash -n "$FUNCS" || { echo "the functions of core/bin/factory.sh could not be extracted"; exit 1; }
# fx <issue> <command> [args]: runs factory code while developing <issue>, with the configuration $FHOME (flat by
# default) and, when BIND names one, the change bound to that component; output in $GH/out, exit status in $GH/rc.
fx() {
  local issue=$1
  shift
  jq --argjson n "$issue" '.issue = $n' "$GH/state.json" >"$GH/s.json" && mv "$GH/s.json" "$GH/state.json"
  (
    cd "$REPO_DIR" || exit 99
    export PATH="$BIN:$PATH" FAKE_GH="$GH"
    set -euo pipefail
    # shellcheck source=/dev/null
    source "$ROOT/core/bin/lib.sh"
    # shellcheck source=/dev/null
    source "$ROOT/core/bin/gates.sh"
    # shellcheck source=/dev/null
    source "$FUNCS"
    # shellcheck disable=SC2034 # read by load_config
    FACTORY_BIN=$ROOT/core/bin FACTORY_HOME=${FHOME:-$FLAT}
    load_config
    [ -z "${BIND:-}" ] || activate_component "$BIND"
    # shellcheck disable=SC2034 # read by the factory's functions
    ISSUE=$issue CHANGE_DIR=$GH/change STATE=$GH/state.json REPO=o/r BRANCH="ai-dev/issue-$issue" FACTORY_PUSH=1 FACTORY_CHECKS=0
    checkpoint() { :; }
    progress_stop() { :; }
    "$@"
  ) >"$GH/out" 2>&1
  echo $? >"$GH/rc"
}
# blocked <issue> <blocked.md> [stage]: the stage (implement by default) of <issue> stops with that report
blocked() {
  local stage=${3:-implement} who="the developer"
  [ "$stage" = implement ] || who="the agent"
  printf '%s\n' "$2" >"$GH/change/blocked.md"
  jq --arg s "$stage" '.stage = $s' "$GH/state.json" >"$GH/s.json" && mv "$GH/s.json" "$GH/state.json"
  fx "$1" handle_blocked "$stage" "$who" "the same tests"
}
# feedback_of: handle_blocked, then prints the feedback it gives the stage that runs again
feedback_of() { handle_blocked "$@"; printf 'FEEDBACK<<%s>>\n' "$BLOCKED_FEEDBACK"; }
ENV_REPORT=$'Category: environment\nTwo tests fail, not my change.'
out() { cat "$GH/out"; }
ran_ok() { [ "$(cat "$GH/rc")" = 0 ] || { echo "the factory code exited with $(cat "$GH/rc"):"; tail -8 "$GH/out"; }; }
waits_for_bug() { # waits_for_bug <issue> <bug>: the run of <issue> stopped factory:waiting, waiting for base bug <bug>
  local s
  s="$(stop_reason "$1") $(stop_waits "$1")"
  [ "$s" = "base-bug $2" ] || printf '#%s does not wait for base bug #%s (stop: %s); output:\n%s\n' "$1" "$2" "$s" "$(tail -6 "$GH/out" 2>/dev/null)"
  has "the labels of #$1" "$(labels_of "$1")" '(^|,)factory:waiting(,|$)'
}
stopped_env() { # stopped_env <issue>: the run stopped blocked-env with factory:blocked
  is "the stop reason of #$1" "$(stop_reason "$1")" blocked-env
  has "the labels of #$1" "$(labels_of "$1")" '(^|,)factory:blocked(,|$)'
  hasnt "the labels of #$1" "$(labels_of "$1")" 'factory:waiting'
}
no_base_bug() { is "base-bug issues" "$(base_bugs)" ""; is "AI requests" "$(ai_requests)" ""; }
the_bug() { open_base_bugs | cut -d' ' -f1; }

# ---- supervisor passes ----
pass() { # pass [--dry-run]: one supervisor pass with MAX places (1 by default); stdout in $GH/sout
  (cd "$REPO_DIR" && env -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS \
    -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    PATH="$BIN:$PATH" FAKE_GH="$GH" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-1}" \
    "$ROOT/core/bin/factory" supervise "$@" >"$GH/sout" 2>"$GH/serr")
  echo $? >"$GH/src"
}
pass_ok() { [ "$(cat "$GH/src")" = 0 ] || { echo "the supervisor exited with $(cat "$GH/src"):"; tail -5 "$GH/serr"; }; }

echo "an environment report whose cause fails on the base branch too"
base_is fail fail pass
new_github
gh_issue 140 type:use-case,factory:implement
blocked 140 $'Category: environment\nTwo tests fail, not my change.'
BUG=$(the_bug)
p=""
add ran_ok
add is "open base-bug issues" "$(open_base_bugs)" "201"
add waits_for_bug 140 201
add is "labels of the AI request #$(parent_of 201) of the base bug" "$(labels_of "$(parent_of 201)")" "priority:must,type:ai-request"
expect "TC-001 an environment report with main red stops #140 factory:waiting for one new base bug #201, the work of a priority:must AI request" "$p"
p=""
add has "the stop comment of #140" "$(stop_comment 140)" "#${BUG:-201}([^0-9]|$)"
add has "the stop comment of #140" "$(stop_comment 140)" '^FAILED tests/cart\.test\.sh$'
add has "the run's log" "$(out)" 'checking main for an environment report'
expect "TC-001 the stop comment names the base bug and quotes main's output FAILED tests/cart.test.sh; the log says it checks main for an environment report" "$p"
p=""
add is "marks of the suites that ran" "$(marks)" "whole"
add hasnt "the directory the whole suite ran in" "$(cat "$GH/marks/whole" 2>/dev/null)" "^$REPO_DIR\$"
expect "TC-013 without components, the whole suite ran, in a worktree of main apart from the working tree" "$p"
p=""
add hasnt "the labels of #140" "$(labels_of 140)" 'factory:blocked'
add hasnt "the stop reason of #140" "$(stop_reason 140)" '^blocked-env$'
before=$(repair_comments 140)
pass
add pass_ok
add is "repair comments on #140 before the supervisor pass" "$before" 0
add is "repair comments on #140 after the supervisor pass" "$(repair_comments 140)" 0
add is "relaunches of #140 while the base bug is open" "$(relaunch_comments 140)" 0
expect "TC-002 #140 is not factory:blocked, its stop is not blocked-env, and a supervisor pass starts no repair (0 repair attempts before and after)" "$p"
p=""
add ran_ok
stop_line=$(grep -nE 'checking main for an environment report' "$GH/out" | head -1 | cut -d: -f1)
end_line=$(grep -nE 'stopped: waiting' "$GH/out" | head -1 | cut -d: -f1)
[ -n "$stop_line" ] && [ -n "$end_line" ] && [ "$stop_line" -lt "$end_line" ] ||
  p+="the log has no 'checking main for an environment report' line (line ${stop_line:-none}) before the stop (line ${end_line:-none}):"$'\n'"$(out)"$'\n'
expect "TC-027 the run's log says it is checking main for an environment report before it stops" "$p"

for category in ENVIRONMENT Environment '  environment, the runner looks broken'; do
  new_github
  gh_issue 140 type:use-case,factory:implement
  blocked 140 "Category:$( [ "${category:0:1}" = ' ' ] || echo ' ')$category"$'\nTwo tests fail, not my change.'
  p=""
  add ran_ok
  add waits_for_bug 140 201
  expect "TC-003 'Category:$category' with main red waits for base bug #201, like environment" "$p"
done

echo "one base bug at a time"
new_github
gh_issue 140 type:use-case,factory:implement
gh_issue 141 type:use-case,factory:implement
blocked 140 "$ENV_REPORT"
first_ai=$(ai_requests)
blocked 141 "$ENV_REPORT"
p=""
add ran_ok
add waits_for_bug 141 201
add is "base-bug issues" "$(base_bugs)" "201"
add is "AI requests after the second run" "$(ai_requests)" "$first_ai"
add is "AI requests" "$first_ai" "200"
expect "TC-004 a second environment report while base bug #201 is open waits for #201: still one base bug and one AI request" "$p"

new_github
gh_issue 299 type:ai-request,priority:must
gh_issue 300 base-bug,type:technical OPEN 299
gh_issue 310 base-bug,type:technical OPEN 299
gh_issue 141 type:use-case,factory:implement
blocked 141 "$ENV_REPORT"
p=""
add ran_ok
add waits_for_bug 141 300
add is "issues created" "$(creations)" 0
expect "TC-005 with open base bugs #300 and #310, an environment report waits for #300 (the lowest) and opens nothing" "$p"

echo "an environment report whose cause passes on the base branch"
base_is pass fail pass
new_github
gh_issue 140 type:use-case,factory:implement
blocked 140 $'Category: environment\n`node` not found on the runner.'
p=""
add ran_ok
add stopped_env 140
add no_base_bug
add is "issues created" "$(creations)" 0
# shellcheck disable=SC2016 # literal backticks
add has "the stop comment of #140" "$(stop_comment 140)" '`node` not found on the runner'
add is "marks of the suites that ran" "$(marks)" "whole"
expect "TC-006 with main green, an environment report stops blocked-env with factory:blocked, quoting the report, after the base check, and opens nothing" "$p"
pass
p=""
add pass_ok
add is "repair comments on #140" "$(repair_comments 140)" 1
expect "TC-006 the supervisor repairs the blocked-env stop" "$p"

echo "the base check cannot run"
base_is fail fail pass
new_github
gh_issue 140 type:use-case,factory:implement
(cd "$REPO_DIR" && git update-ref -d refs/remotes/origin/main)
blocked 140 "$ENV_REPORT"
p=""
add ran_ok
add stopped_env 140
add has "the run's log" "$(out)" 'base check could not run'
add no_base_bug
expect "TC-007 when the worktree of main cannot be prepared, an environment report stops blocked-env and the log says the base check could not run" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
blocked 140 $'Category: base-branch\nTests outside this change fail.'
p=""
[ "$(cat "$GH/rc")" != 0 ] || p+="a base-branch report went on although the worktree could not be prepared"$'\n'
add has "the run's output" "$(out)" 'could not prepare a worktree'
add hasnt "the stop reason of #140" "$(stop_reason 140)" '^blocked-env$'
add no_base_bug
expect "TC-009 with the same unpreparable worktree, a base-branch report still dies with could not prepare a worktree, no blocked-env stop" "$p"
(cd "$REPO_DIR" && git update-ref refs/remotes/origin/main HEAD)

new_github
gh_issue 140 type:use-case,factory:implement
touch "$GH/setup-fails"
blocked 140 "$ENV_REPORT"
p=""
add ran_ok
add stopped_env 140
add has "the run's log" "$(out)" 'base check could not run'
add no_base_bug
expect "TC-008 when the project setup fails on main, an environment report stops blocked-env and the log says the base check could not run" "$p"

echo "the suite of the change's components"
base_is pass fail pass
new_github
gh_issue 140 type:use-case,factory:implement
FHOME=$MONO BIND=agent blocked 140 "$ENV_REPORT"
p=""
add ran_ok
add is "marks of the suites that ran" "$(marks)" "agent"
add hasnt "the directory the agent suite ran in" "$(cat "$GH/marks/agent" 2>/dev/null)" "^$REPO_DIR/?\$"
add waits_for_bug 140 201
expect "TC-010 a change bound to agent, whose suite fails on main: only the agent suite ran, in a worktree, and #140 waits for a base bug" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
FHOME=$MONO BIND=server blocked 140 "$ENV_REPORT"
p=""
add ran_ok
add is "marks of the suites that ran" "$(marks)" "server"
add stopped_env 140
add no_base_bug
expect "TC-011 a change bound to server, whose suite passes on main: only the server suite ran and #140 stops blocked-env although agent is red" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
FHOME=$MONO blocked 140 "$ENV_REPORT" spec
p=""
add ran_ok
add is "marks of the suites that ran" "$(marks)" "agent server"
add waits_for_bug 140 201
expect "TC-012 a change bound to no component yet: every component's suite ran and #140 waits for a base bug, the agent suite failing" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
printf 'Category: base-branch\nTests outside this change fail.\n' >"$GH/change/blocked.md"
FHOME=$MONO BIND=server fx 140 feedback_of implement "the developer" "the same tests"
p=""
add ran_ok
add is "marks of the suites that ran" "$(marks)" "server"
add has "the feedback" "$(out)" 'FEEDBACK<<.*the whole suite passes'
add no_base_bug
expect "TC-014 a base-branch report of a change bound to server runs the server suite only, as for an environment report, and it passes" "$p"

echo "reports that are not checked on the base branch"
base_is fail fail pass
for report in 'npm install left-pad fails: no network.' 'pip install requests fails.' 'git clone of the vendor repository fails.' 'The runner is offline.' 'The registry says NO NETWORK.'; do
  new_github
  gh_issue 140 type:use-case,factory:implement
  blocked 140 "Category: environment"$'\n'"$report"
  p=""
  add ran_ok
  add is "the stop reason of #140" "$(stop_reason 140)" dependency
  add has "the labels of #140" "$(labels_of 140)" '(^|,)factory:needs-human(,|$)'
  add is "marks of the suites that ran" "$(marks)" ""
  add no_base_bug
  case $report in
    *NO\ NETWORK*) expect "TC-016 an environment report naming a download in upper case ('$report') is a dependency stop, with no base check" "$p" ;;
    *) expect "TC-015 an environment report about a download ('$report') is a dependency stop for the owner, with no base check" "$p" ;;
  esac
done

echo "the other categories are unchanged"
new_github
gh_issue 140 type:use-case,factory:implement
blocked 140 $'Category: base-branch\nTests outside this change fail.'
p=""
add ran_ok
add waits_for_bug 140 201
add has "the stop comment of #140" "$(stop_comment 140)" 'The developer reports tests that fail outside this change'
expect "TC-017 a base-branch report with main red waits for base bug #201, its stop comment unchanged" "$p"

base_is pass fail pass
new_github
gh_issue 140 type:use-case,factory:implement
printf 'Category: base-branch\nTests outside this change fail.\n' >"$GH/change/blocked.md"
fx 140 feedback_of implement "the developer" "the same tests"
p=""
add ran_ok
add has "the feedback" "$(out)" 'FEEDBACK<<.*the whole suite passes'
add is "the stop comment of #140" "$(stop_comment 140)" ""
expect "TC-017 a base-branch report with main green returns for another attempt, its feedback saying the whole suite passes" "$p"

base_is fail fail pass
other() { # other <expected reason> <expected label> <blocked.md> [waiting on]
  new_github
  gh_issue 7 type:use-case
  gh_issue 140 type:use-case,factory:implement
  blocked 140 "$3"
  p=""
  add ran_ok
  add is "the stop reason of #140" "$(stop_reason 140)" "$1"
  add has "the labels of #140" "$(labels_of 140)" "(^|,)factory:$2(,|$)"
  [ -z "${4:-}" ] || add is "the issue #140 waits on" "$(stop_waits 140)" "$4"
  add is "marks of the suites that ran" "$(marks)" ""
  add no_base_bug
}
other dependency needs-human $'Category: dependency\nThe cart needs decimal.js 10.'
expect "TC-018 a dependency report still stops for the owner, with no base check" "$p"
other feature-path needs-input $'Category: feature-path\nStep 2 needs a phone.'
expect "TC-018 a feature-path report still stops needs-input, with no base check" "$p"
other waiting-issue waiting $'Category: issue\nThe cart is built by #7, not on main yet.' 7
expect "TC-018 an issue report naming open #7 still waits for #7, with no base check" "$p"
other contract needs-input $'Category: contract\nThe contract has no error for an empty cart.'
expect "TC-018 a contract report still stops needs-input, with no base check" "$p"
other blocked-env blocked $'Category: other\nSomething odd.'
expect "TC-018 an unknown category still stops blocked-env, with no base check" "$p"
other blocked-env blocked $'Something odd, with no category line.'
expect "TC-018 a report without a category line still stops blocked-env, with no base check" "$p"

echo "resuming"
new_github
gh_issue 140 type:use-case,factory:implement
blocked 140 "$ENV_REPORT"
pass
open_relaunches=$(relaunch_comments 140)
close_issue 201
pass
p=""
add pass_ok
add is "relaunches of #140 while #201 is open" "$open_relaunches" 0
add is "relaunches of #140 after #201 is closed" "$(relaunch_comments 140)" 1
add is "the stage #140 resumes at" "$(comments_of 140 | sed -nE 's/.*"action":"relaunch".*"progress":"([^"/]*)\/.*/\1/p' | tail -1)" implement
expect "TC-019 #140, waiting after an environment report, is not relaunched while #201 is open and is resumed at implement once it is closed" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
gh_issue 141 type:use-case,factory:implement
blocked 140 $'Category: base-branch\nTests outside this change fail.'
blocked 141 "$ENV_REPORT"
close_issue 201
MAX=2 pass
p=""
add pass_ok
add is "relaunches of #140 (base-branch report)" "$(relaunch_comments 140)" 1
add is "relaunches of #141 (environment report)" "$(relaunch_comments 141)" 1
expect "TC-020 when base bug #201 is closed, both waiting issues are resumed, from a base-branch and from an environment report" "$p"

echo "errors and repeats"
new_github
gh_issue 140 type:use-case,factory:implement
touch "$GH/refuse-create-work"
blocked 140 "$ENV_REPORT"
p=""
[ "$(cat "$GH/rc")" != 0 ] || p+="the run went on although the base bug could not be opened"$'\n'
add has "the run's output" "$(out)" 'could not open the base-bug issue'
add hasnt "the stop reason of #140" "$(stop_reason 140)" '^blocked-env$'
add hasnt "the labels of #140" "$(labels_of 140)" 'factory:blocked'
expect "TC-021 when the base bug cannot be opened, the environment report dies with could not open the base-bug issue, never blocked-env" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
blocked 140 "$ENV_REPORT"
blocked 140 "$ENV_REPORT"
pass
p=""
add ran_ok
add waits_for_bug 140 201
add is "base-bug issues" "$(base_bugs)" "201"
add is "AI requests" "$(ai_requests)" "200"
add is "repair comments on #140" "$(repair_comments 140)" 0
expect "TC-022 a rerun of the environment report before #201 is closed waits for #201 again: no second base bug, 0 repair attempts" "$p"

for stage in tests spec; do
  new_github
  gh_issue 140 "type:use-case,factory:$stage"
  blocked 140 "$ENV_REPORT" "$stage"
  p=""
  add ran_ok
  add waits_for_bug 140 201
  add is "the stage of the stop" "$(stop_marker_of 140 | jq -r .stage 2>/dev/null)" "$stage"
  expect "TC-026 an environment report of the $stage stage with main red waits for base bug #201" "$p"
done

echo "a full run whose developer reports an environment problem"
RUN=$TMP/run
git init -q --bare "$TMP/origin.git"
mkdir -p "$RUN/src" "$RUN/suite"
(
  cd "$RUN" || exit 1
  G init -q -b main && echo base >src/base.txt
  printf '#!/bin/sh\necho "FAILED tests/cart.test.sh"\nexit 1\n' >suite/whole.sh
  G add -A && G commit -q -m init
  G remote add origin "$TMP/origin.git" && G push -q origin main
  "$ROOT/install.sh" --from "$ROOT" --target "$RUN" >/dev/null
  cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_REQUIRED_TOOLS=()
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
project_tests() { sh suite/whole.sh; }
EOF
  G add -A && G commit -q -m factory && G push -q origin main
) >"$TMP/run-setup.log" 2>&1
full_run() { # full_run <issue>: the factory takes the issue until it stops
  (cd "$RUN" && env PATH="$BIN:$PATH" FAKE_GH="$GH" FACTORY_TRUSTED_ACTORS=owner FACTORY_LOG_DIR="$TMP/logs" FACTORY_SECURITY=0 \
    GIT_AUTHOR_NAME=factory GIT_AUTHOR_EMAIL=factory@example.com GIT_COMMITTER_NAME=factory GIT_COMMITTER_EMAIL=factory@example.com \
    .factory/core/bin/factory run "$1" </dev/null >"$GH/run.log" 2>&1)
  echo $? >"$GH/rc"
  (cd "$RUN" && git reset -q --hard && git clean -fdq && git switch -q main) >/dev/null 2>&1
}
prepare_at_implement() { # prepare_at_implement <issue>: its work branch, left at the implement stage
  local c="docs/changes/2026-12-01-1200-issue-$1-add-items-to-the-cart"
  (
    cd "$RUN" || exit 1
    G switch -q -c "ai-dev/issue-$1" main
    mkdir -p "$c"
    jq -n --argjson n "$1" '{issue: $n, stage: "implement", round: 0, series_start: 0, pr: ""}' >"$c/state.json"
    printf '| TC-001 | FR-CART-001 | unit | Given an empty cart, When add, Then 1 item |\n' >"$c/testcases.md"
    G add -A && G commit -q -m "state of #$1" && G push -q origin "ai-dev/issue-$1"
    G switch -q main && G branch -q -D "ai-dev/issue-$1"
  ) >>"$TMP/run-setup.log" 2>&1
}
new_github
ISSUE_FULL=$(fresh_issue)
gh_issue "$ISSUE_FULL" type:use-case,factory:implement OPEN null 'Add items to the cart' 'As a shopper I want to add items.'
prepare_at_implement "$ISSUE_FULL"
full_run "$ISSUE_FULL"
FULL_BUG=$(the_bug)
p=""
[ -n "$FULL_BUG" ] || p+="no base bug was opened; the run said:"$'\n'"$(tail -12 "$GH/run.log")"$'\n'
add is "the agents of the run" "$(tr '\n' ',' <"$GH/agents" 2>/dev/null)" "Developer,"
add waits_for_bug "$ISSUE_FULL" "${FULL_BUG:-none}"
add has "the labels of the AI request of the base bug" "$(labels_of "$(parent_of "${FULL_BUG:-0}")")" '^priority:must,type:ai-request$'
add is "repair comments on #$ISSUE_FULL" "$(repair_comments "$ISSUE_FULL")" 0
expect "TC-025 a full run whose developer reports an environment problem on a red main ends waiting for a new base bug, with no repair" "$p"
MAX=2 pass --dry-run
p=""
add pass_ok
add has "the supervisor's queue" "$(grep -E '^queue:' "$GH/sout")" "order #${FULL_BUG:-none} \\(base bug\\)"
expect "TC-025 the supervisor's queue lists the base bug first" "$p"
(
  cd "$RUN" || exit 1
  printf '#!/bin/sh\necho "all tests pass"\n' >suite/whole.sh
  G commit -q -am "fix the base bug" && G push -q origin main
) >>"$TMP/run-setup.log" 2>&1
[ -z "$FULL_BUG" ] || close_issue "$FULL_BUG"
touch "$GH/env-fixed"
: >"$GH/agents"
full_run "$ISSUE_FULL"
p=""
add is "the first agent of the second run" "$(head -1 "$GH/agents")" "Developer"
add hasnt "the agents of the second run" "$(cat "$GH/agents")" 'specifier|writer|designer|Test author'
expect "TC-025 once the base bug is closed and main green, the second run of #$ISSUE_FULL resumes at the developer stage" "$p"

echo "documentation"
# The `Category: environment` entry of WORKFLOW.md's list of categories: from it to the next `Category: ...` entry.
# shellcheck disable=SC2016 # literal backticks
categories=$(grep -F '`Category: environment`' core/docs/WORKFLOW.md | head -1)
env_sentences=""
if [ -n "$categories" ]; then
  env_sentences=${categories#*\`Category: environment\`}
  env_sentences=${env_sentences%%\`Category: *}
fi
p=""
add has "WORKFLOW.md on an environment report" "$env_sentences" 'base check|base branch'
add has "WORKFLOW.md on an environment report" "$env_sentences" 'base[ -]bug'
add has "WORKFLOW.md on an environment report" "$env_sentences" 'blocked-env'
add has "WORKFLOW.md on an environment report" "$env_sentences" 'repair'
# shellcheck disable=SC2016 # literal backticks
add has "core/docs/WORKFLOW.md" "$(cat core/docs/WORKFLOW.md)" '`Category: base-branch`'
expect "TC-023 WORKFLOW.md says an environment report also runs the base check: failing, it waits for a base bug; passing, blocked-env for repair; base-branch kept" "$p"
handle_comment=$(awk '/^# handle_blocked / {on = 1} on && !/^#/ {exit} on' core/bin/factory.sh | tr '\n' ' ')
p=""
add hasnt "the comment above handle_blocked" "$handle_comment" 'environment included'
add has "the comment above handle_blocked" "$handle_comment" 'environment'
add has "the comment above handle_blocked" "$handle_comment" 'base check'
expect "TC-023 the comment above handle_blocked no longer lists environment as a plain blocked-env stop and names the base check" "$p"

SENTENCE='An environment stop whose cause also fails on the base branch opens a base bug instead of going to repair, so every issue of that component waits for one fix.'
p=""
cat CHANGELOG.md changelog.d/*.md 2>/dev/null | grep -qF -- "$SENTENCE" || p="neither CHANGELOG.md nor a changelog.d fragment says: $SENTENCE"
expect "TC-024 the changelog says an environment stop failing on the base branch opens a base bug instead of going to repair" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
