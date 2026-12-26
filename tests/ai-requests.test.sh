#!/usr/bin/env bash
# The factory's own work opened as AI requests in the owner's priority queue (#91). The factory code that opens issues
# (create_followups, wait_for_base_fix, stage_split of core/bin/factory.sh, with core/bin/lib.sh) runs against a fake
# GitHub that keeps issues, labels, sub-issue links and comments, and logs every call; supervisor passes and a full
# factory run use the same fake GitHub. Then the documentation checks. Offline: no GitHub, no Claude.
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
TAB=$'\t'
G() { git -c user.name=t -c user.email=t@t "$@"; }

# ---- the fake GitHub ----
# State in $FAKE_GH: issues.json ([{number, title, body, labels: [names], state, parent, linked, author, createdAt,
# comments: [{author, body, createdAt}]}]), labels.json ([{name, color, description}]), next (the next issue number,
# 200 at first), runs.json (factory runs). Every call is logged, one line, to calls. Like GitHub, creating or editing
# an issue with a label that does not exist fails. Files refuse-<what> make calls fail: refuse-create-ai (creating an
# issue labelled type:ai-request), refuse-create-work (creating any other issue), refuse-create-work-once (the next
# creation of any other issue only), refuse-view-<n> (reading issue n), refuse-label-create, refuse-link (sub-issue
# links), refuse-writes-after-link (every write, an issue or label write or an API call other than GET, once a sub-issue
# link was made: the first write that follows the link fails), refuse-label-list (reading the repository's labels,
# by gh label list or gh api .../labels/<name>). The file fail-after-create-ai makes the creation of an issue labelled
# type:ai-request create it, then exit non-zero (a timeout after GitHub created it).
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
S=$FAKE_GH
I=$S/issues.json L=$S/labels.json
all="$*"
printf '%s\n' "${all//$'\n'/\\n}" >>"$S/calls"
fail() { echo "$1" >&2; exit 1; }
refused() { [ -e "$S/refuse-$1" ]; }
after_link() { refused writes-after-link && [ -e "$S/linkseq" ]; }
case "$1 ${2:-}" in
  "issue comment"|"issue edit"|"issue close"|"issue create"|"label create"|"label edit"|"label delete")
    after_link && fail 'gh: HTTP 502 (a write after the link, refused by the test)' ;;
esac
put() { jq "$@" "$I" >"$I.tmp" && mv "$I.tmp" "$I"; }
exists() { jq -e --argjson n "$1" 'any(.[]; .number == $n)' "$I" >/dev/null 2>&1; }
label_exists() { jq -e --arg n "$1" 'any(.[]; .name == $n)' "$L" >/dev/null; }
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }
# An issue as gh shows it.
VIEW='{number, title, body, state, createdAt, labels: (.labels | map({name: .})), author: {login: .author},
  comments: (.comments // [] | map({author: {login: .author}, body, createdAt}))}'
pick() { # pick <fields, comma-separated> <filter>: selects fields of each object, then applies the -q filter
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
  [ "$method" = GET ] || ! after_link || fail 'gh: HTTP 502 (a write after the link, refused by the test)'
  out='{}'
  path=${path%%\?*}
  if [ "$path" = user ]; then out='{"login": "owner"}'
  elif [[ $path =~ /labels/([^/]+)$ ]]; then
    refused label-list && fail 'gh: error connecting to api.github.com'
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
      refused link && fail 'gh: Resource not accessible by integration (HTTP 403)'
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
    refused "view-$n" && fail 'gh: error connecting to api.github.com'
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
  "label list") # --search is a substring match, as on GitHub
    refused label-list && fail 'gh: error connecting to api.github.com'
    jq -c --arg s "$search" '[.[] | select(.name | ascii_downcase | contains($s | ascii_downcase)) | {name, color, description}]' "$L" |
      pick "$jsonf" "$filter" ;;
  "label create")
    refused label-create && fail 'gh: Resource not accessible by integration (HTTP 403)'
    if label_exists "$name"; then
      [ "$force" = 1 ] || fail "label with name \"$name\" already exists; use \`--force\` to update its color and description"
      jq --arg n "$name" --arg c "$color" --arg d "$desc" 'map(if .name == $n then .color = $c | .description = $d else . end)' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    else
      jq --arg n "$name" --arg c "$color" --arg d "$desc" '. + [{name: $n, color: $c, description: $d}]' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    fi ;;
  "issue create")
    ai=0
    if printf '%s\n' "${labels[@]}" | grep -qx 'type:ai-request'; then ai=1; refused create-ai && fail 'gh: HTTP 502 (refused by the test)'
    else
      refused create-work && fail 'gh: HTTP 502 (refused by the test)'
      refused create-work-once && { rm -f "$S/refuse-create-work-once"; fail 'gh: HTTP 502 (refused once by the test)'; }
    fi
    check_labels "${labels[@]}"
    n=$(cat "$S/next" 2>/dev/null || echo 200); echo $((n + 1)) >"$S/next"
    put --argjson n "$n" --arg t "$title" --arg b "$body" --argjson l "$(labels_json "${labels[@]}")" --arg at "$(now)" \
      '. + [{number: $n, title: $t, body: $b, labels: $l, state: "OPEN", parent: null, author: "owner", createdAt: $at, comments: []}]'
    [ "$ai" = 0 ] || [ ! -e "$S/fail-after-create-ai" ] || fail 'gh: HTTP 504 (timeout after the issue was created, by the test)'
    echo "https://github.com/o/r/issues/$n" ;;
  "issue edit")
    exists "$num" || fail "could not resolve to an issue with the number of $num"
    check_labels "${labels[@]}"
    put --argjson n "$num" --argjson a "$(labels_json "${labels[@]}")" --argjson r "$(labels_json "${removes[@]}")" \
      'map(if .number == $n then .labels = ((.labels + $a | unique) - $r) else . end)'
    [ -z "$title" ] || put --argjson n "$num" --arg t "$title" 'map(if .number == $n then .title = $t else . end)'
    [ "$has_body" = 0 ] || put --argjson n "$num" --arg b "$body" 'map(if .number == $n then .body = $b else . end)' ;;
  "issue view")
    refused "view-$num" && fail 'gh: error connecting to api.github.com'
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
  "pr create") printf '%s\n' "$title" >"$S/pr-title"; echo "https://github.com/o/r/pull/61" ;;
  "pr view") echo MERGED ;;
esac
exit 0
EOF
# The fake claude for the supervisor: the ranking agent answers $FAKE_GH/ranking.json, or fails when there is none; the
# probe prints the nonce it reads, as on a working runner. In a factory run, the functional specifier reports that tests
# fail outside the change (a base-branch block).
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
case "$prompt" in
  *"## Functional specifier"*)
    change=$(sed -n 's/^- Change folder: \([^ ]*\).*/\1/p' <<<"$prompt" | head -1)
    printf 'Category: base-branch\nTests outside this change fail.\n' >"$change/blocked.md"
    echo '{"result":"blocked","permission_denials":[]}'
    exit 0 ;;
esac
cat .factory-probe
EOF
for t in bwrap socat; do printf '#!/bin/sh\nexit 0\n' >"$BIN/$t"; done
chmod +x "$BIN"/*

GH=""
new_github() { # a fresh fake GitHub whose only label is ai-dev, left by an older version of the factory
  GH=$(mktemp -d "$TMP/gh.XXXXXX")
  echo '[]' >"$GH/issues.json"
  echo '[{"name": "ai-dev", "color": "0E8A16", "description": ""}]' >"$GH/labels.json"
  : >"$GH/calls"
  mkdir -p "$GH/change"
}
# gh_issue <number> <labels, comma-separated> [OPEN|CLOSED] [parent] [title] [body]: one issue of the owner
gh_issue() {
  local par=${4:-null}
  jq --argjson n "$1" --arg l "$2" --arg s "${3:-OPEN}" --argjson p "$par" --arg t "${5:-Issue $1}" --arg b "${6:-}" \
    '. + [{number: $n, title: $t, body: $b, labels: ($l | split(",") | map(select(length > 0))), state: $s, parent: $p,
      author: "owner", createdAt: "2026-11-01T00:00:00Z", comments: []}]' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
}
gh_labels() { # gh_labels <name>...: labels that exist, with the owner's own colour and description
  local l
  for l in "$@"; do
    jq --arg n "$l" '. + [{name: $n, color: "000000", description: "the owner'"'"'s"}]' "$GH/labels.json" >"$GH/l.json" && mv "$GH/l.json" "$GH/labels.json"
  done
}
relabel() { # relabel <issue> <labels, comma-separated>: the owner changes the labels
  jq --argjson n "$1" --arg l "$2" 'map(if .number == $n then .labels = ($l | split(",") | map(select(length > 0))) else . end)' \
    "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
}
close_issue() { jq --argjson n "$1" 'map(if .number == $n then .state = "CLOSED" else . end)' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"; }
created() { jq -r '[.[] | select(.number >= 200)] | length' "$GH/issues.json"; } # issues the code opened
labels_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .labels | sort | join(",")' "$GH/issues.json"; }
parent_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .parent // "-"' "$GH/issues.json"; }
body_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .body' "$GH/issues.json"; }
title_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .title' "$GH/issues.json"; }
ai_requests() { jq -r '.[] | select(.labels | index("type:ai-request")) | .number' "$GH/issues.json" | tr '\n' ' ' | sed 's/ $//'; }
opened() { # each issue the code opened: "<number> <labels> <parent>"
  jq -r '.[] | select(.number >= 200) | "\(.number) \(.labels | sort | join(",")) \(.parent // "-")"' "$GH/issues.json"
}
is() { [ "$2" = "$3" ] || printf '%s: %s, expected %s\n' "$1" "${2:-(nothing)}" "${3:-(nothing)}"; }
has() { grep -qiE -- "$3" <<<"$2" || printf '%s does not match /%s/:\n%s\n' "$1" "$3" "$2"; }
hasnt() { ! grep -qiE -- "$3" <<<"$2" || printf '%s matches /%s/:\n%s\n' "$1" "$3" "$2"; }

# ---- the factory's code, run against the fake GitHub ----
# Every function and every literal setting of core/bin/factory.sh, without its top-level run. Two boundaries of a run
# are replaced: the stop for the owner (it comments, commits and pushes) records its kind and marker in $GH/stop and
# ends the run; checkpoint (a commit and a push) does nothing.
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
REPO_DIR=$TMP/repo
mkdir -p "$REPO_DIR/server" "$REPO_DIR/app" "$TMP/home"
(cd "$REPO_DIR" && G init -q -b main && echo base >README.md && G add -A && G commit -q -m init && git update-ref refs/remotes/origin/main HEAD)
printf 'FACTORY_BASE_BRANCH=main\nproject_tests() { :; }\n' >"$TMP/home/config.sh"
fx() { # fx <issue> <command> [args]: runs factory code while developing <issue>; output in $GH/out, exit status in $GH/rc
  local issue=$1
  shift
  rm -f "$GH/stop"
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
    FACTORY_BIN=$ROOT/core/bin FACTORY_HOME=$TMP/home
    load_config
    # shellcheck disable=SC2034 # read by the factory's functions
    ISSUE=$issue CHANGE_DIR=$GH/change STATE=$GH/state.json REPO=o/r BRANCH="ai-dev/issue-$issue" FACTORY_PUSH=1 FACTORY_CHECKS=0
    stop_for_user() { printf '%s\t%s\t%s\n' "$1" "$2" "${4:-}" >"$FAKE_GH/stop"; exit 0; }
    checkpoint() { :; }
    "$@"
  ) >"$GH/out" 2>&1
  echo $? >"$GH/rc"
}
triage() { # triage <finding>...: a triage file of non-blocking findings that ask for an issue; prints its path
  local f=$GH/triage.json
  printf '%s\n' "$@" | jq -s 'map({blocking: false, reason: "r", followup: "issue", consequence: "it will go wrong", todo: "do it"} + .)' >"$f"
  echo "$f"
}
followup() { # followup <issue> <finding>...: the triage of PR #50 of <issue> opens the follow-ups
  local issue=$1
  shift
  fx "$issue" create_followups 50 "$(triage "$@")"
}
ran_ok() { [ "$(cat "$GH/rc")" = 0 ] || { echo "the factory code exited with $(cat "$GH/rc"):"; tail -8 "$GH/out"; }; }
stopped_waiting_on() { # the run stopped for the base bug, waiting for issue <n>
  local s
  s=$(cat "$GH/stop" 2>/dev/null)
  [ "$(cut -f2 <<<"$s")" = base-bug ] && [ "$(cut -f3 <<<"$s" | jq -r .waiting_on 2>/dev/null)" = "$1" ] ||
    printf 'the run did not stop waiting for #%s (stop: %s); output:\n%s\n' "$1" "${s:-none}" "$(tail -5 "$GH/out")"
}
base_bug() { fx "$1" wait_for_base_fix "The suite fails outside this change." "FAILED tests/cart.test.sh"; }

# ---- supervisor passes ----
pass() { # pass [--dry-run]: one supervisor pass with MAX places (1 by default); stdout in $GH/sout, exit status in $GH/src
  (cd "$REPO_DIR" && env -u FACTORY_LABEL -u FACTORY_WORKFLOW -u FACTORY_BASE_BRANCH -u FACTORY_QUEUE_LABEL -u FACTORY_QUEUE_SKIP_LABELS \
    -u FACTORY_QUEUE_BY_REQUEST -u FACTORY_LIMIT_PATTERN -u GH_TOKEN -u GITHUB_TOKEN \
    PATH="$BIN:$PATH" FAKE_GH="$GH" GITHUB_REPOSITORY=o/r FACTORY_TRUSTED_ACTORS=owner FACTORY_MAX_ACTIVE="${MAX:-1}" \
    "$ROOT/core/bin/factory" supervise "$@" >"$GH/sout" 2>"$GH/serr")
  echo $? >"$GH/src"
}
pass_ok() { [ "$(cat "$GH/src")" = 0 ] || { echo "the supervisor exited with $(cat "$GH/src"):"; tail -5 "$GH/serr"; }; }
says() { grep -qxF -- "$1" "$GH/sout" || printf 'the summary has no line "%s":\n%s\n' "$1" "$(cat "$GH/sout")"; }
queue_is() { # the order on the queue line
  local q
  q=$(sed -nE 's/^queue:.*; order (.*)$/\1/p' "$GH/sout" | sed 's/ (by age)$//')
  [ "$q" = "$1" ] || printf 'queue order "%s", expected "%s":\n%s\n' "$q" "$1" "$(cat "$GH/sout")"
}
line_of() { grep -E "^#$1${TAB}" "$GH/sout"; }
not_launched() { line_of "$1" | grep -F "not launched" | grep -qF -- "$2" || printf 'no "not launched" line of #%s with "%s":\n%s\n' "$1" "$2" "$(cat "$GH/sout")"; }
# The issues launched: dispatches of the factory workflow, with the issue number as input.
launched() {
  grep -E '^workflow run (.* )?factory\.yml( |$)' "$GH/calls" | sed -nE 's/.* (-f|-F|--field|--raw-field) issue=([0-9]+)( .*|$)/\2/p' |
    tr '\n' ' ' | sed 's/ $//'
}
writes() { grep -E '^(issue (comment|edit|close|create)|label (create|edit|delete)|workflow run)( |$)' "$GH/calls"; }
no_writes() { local w; w=$(writes); [ -z "$w" ] || printf 'write calls to GitHub:\n%s\n' "$w"; }
priority_writes() { # calls that add, remove or change a priority label after the issue exists
  grep -E '^(issue edit .*(--add-label|--remove-label) [^ ]*priority:|label (edit|delete) priority:|label create priority:.* (--force|-f)( |$))' "$GH/calls" |
    sed 's/^/priority write: /'
}

echo "follow-ups of an issue of an open request"
new_github
gh_issue 89 type:request,priority:should
gh_issue 120 type:use-case OPEN 89
followup 120 '{"id": "R1-01", "title": "Fix X", "kind": "bug"}'
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened)" "200 type:technical 120"
expect "TC-001 a follow-up of use case #120 of open request #89 is one type:technical sub-issue of #120, without priority, no AI request" "$p"

new_github
gh_issue 89 type:request,priority:should
gh_issue 120 type:use-case OPEN 89
gh_issue 121 type:technical OPEN 120
followup 121 '{"id": "R1-01", "title": "Fix X", "kind": "bug"}' '{"id": "R1-02", "title": "Fix Y", "kind": "improvement"}'
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 type:technical 121 201 type:technical 121 "
expect "TC-001 follow-ups of a technical task two levels below an open request stay its sub-issues, none opens an AI request" "$p"

echo "follow-ups of an issue of no open request"
new_github
gh_issue 67 bug
followup 67 '{"id": "R1-01", "title": "Fix X", "kind": "improvement"}'
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:could,type:ai-request - 201 type:technical 200 "
expect "TC-002 a follow-up of loose issue #67 is the type:technical sub-issue of a new AI request labelled type:ai-request and priority:could" "$p"

new_github
gh_issue 89 type:request,priority:should CLOSED
gh_issue 120 type:use-case OPEN 89
followup 120 '{"id": "R1-01", "title": "Fix X", "kind": "improvement"}'
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:could,type:ai-request - 201 type:technical 200 "
expect "TC-002 a follow-up of a use case whose request is closed goes to a new AI request" "$p"

new_github
gh_issue 89 type:request,priority:should
gh_issue 120 type:use-case OPEN 89
touch "$GH/refuse-view-89"
followup 120 '{"id": "R1-01", "title": "Fix X", "kind": "improvement"}'
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:could,type:ai-request - 201 type:technical 200 "
expect "TC-002 a follow-up of a use case whose request cannot be read goes to a new AI request" "$p"

new_github
gh_issue 67 bug
followup 67 '{"id": "R1-01", "title": "Fix X", "kind": "improvement"}' '{"id": "R1-02", "title": "Fix Y", "kind": "documentation"}'
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" \
  "200 priority:could,type:ai-request - 201 type:technical 200 202 priority:could,type:ai-request - 203 type:technical 202 "
expect "TC-002 two follow-ups of a loose issue open two AI requests, one each" "$p"

new_github
gh_issue 67 bug
followup 67 '{"id": "R1-01", "title": "A bug", "kind": "bug"}' '{"id": "R1-02", "title": "An improvement", "kind": "improvement"}' \
  '{"id": "R1-03", "title": "Some documentation", "kind": "documentation"}' '{"id": "R1-04", "title": "Not judged"}' \
  '{"id": "R1-05", "title": "Judged oddly", "kind": "urgent"}' '{"id": "R1-06", "title": "Judged a number", "kind": 5}'
priorities() { jq -r '.[] | select(.labels | index("type:ai-request")) | "\(.title): \([.labels[] | select(startswith("priority:"))] | join(","))"' "$GH/issues.json"; }
p=""
add ran_ok
add is "priority labels of the AI requests" "$(priorities | tr '\n' ';')" \
  "[#67] A bug: priority:should;[#67] An improvement: priority:could;[#67] Some documentation: priority:could;[#67] Not judged: priority:could;[#67] Judged oddly: priority:could;[#67] Judged a number: priority:could;"
expect "TC-003 an AI request gets priority:should for a bug, priority:could for an improvement, documentation, no or an unknown judgement" "$p"

echo "the base bug"
new_github
gh_issue 140 type:use-case,factory:implement
base_bug 140
p=""
add ran_ok
add is "labels of AI request #200" "$(labels_of 200)" "priority:must,type:ai-request"
expect "TC-004 the factory opens an AI request labelled exactly type:ai-request and priority:must for the base bug" "$p"
p=""
add is "labels of the base bug #201" "$(labels_of 201)" "base-bug,type:technical"
add is "parent of the base bug #201" "$(parent_of 201)" "200"
expect "TC-004 the base bug is labelled base-bug and type:technical, as a sub-issue of the AI request" "$p"
p=""
add stopped_waiting_on 201
expect "TC-004 the run of #140 stops waiting for the base bug #201" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
touch "$GH/refuse-link"
base_bug 140
p=""
add ran_ok
add has "the body of the base bug" "$(body_of 201)" 'Part of #200'
add stopped_waiting_on 201
expect "TC-004 when the sub-issue link is refused, the base bug's body says Part of #200 and the run still waits for it" "$p"

new_github
gh_issue 149 type:ai-request,priority:must
gh_issue 150 base-bug,type:technical OPEN 149
gh_issue 141 type:use-case,factory:implement
base_bug 141
p=""
add ran_ok
add is "issues opened" "$(created)" 0
add stopped_waiting_on 150
expect "TC-005 with base bug #150 of an AI request open, another change opens nothing and waits for #150" "$p"

new_github
gh_issue 150 base-bug,type:technical,ai-dev
gh_issue 141 type:use-case,factory:implement
base_bug 141
p=""
add ran_ok
add is "issues opened" "$(created)" 0
add stopped_waiting_on 150
expect "TC-005 a legacy open base-bug issue, under no AI request, is reused: no AI request is opened" "$p"

echo "resuming"
new_github
gh_issue 67 bug
F1='{"id": "R1-01", "title": "Fix X", "kind": "bug"}'
followup 67 "$F1"
followup 67 "$F1"
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:should,type:ai-request - 201 type:technical 200 "
expect "TC-006 the triage run again opens no second AI request and no second follow-up" "$p"

new_github
gh_issue 67 bug
gh_issue 200 type:ai-request,priority:should OPEN null '[#67] Fix X' $'The agent factory opened this AI request.\n<!-- factory-priority: should -->'
echo 201 >"$GH/next"
printf '# Follow-ups of #67\n\nNon-blocking review findings.\n\n## R1-01 Fix X\n\nAI request: https://github.com/o/r/issues/200\n\ndo it\n' >"$GH/change/followups.md"
followup 67 "$F1"
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:should,type:ai-request - 201 type:technical 200 "
expect "TC-006 after a crash between the AI request and its work, the rerun opens the work under that AI request and no second one" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
base_bug 140
base_bug 140
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:must,type:ai-request - 201 base-bug,type:technical 200 "
add stopped_waiting_on 201
expect "TC-006 the base bug check run again opens no second AI request and no second base bug" "$p"

echo "split sub-issues"
split_state() { jq -n '{issue: 120, stage: "split", round: 0, pr: "60", components: ["server", "app"], contract: "docs/specifications/cart/contract.md"}' >"$GH/state.json"; }
split() { # the split stage of #120 in a project of two components, its specification pull request #60 merged
  # shellcheck disable=SC2034 # read by stage_split
  FACTORY_COMPONENTS=("server=server/" "app=app/")
  stage_split
}
new_github
gh_issue 89 type:request,priority:should
gh_issue 120 type:use-case OPEN 89 'Show the position'
split_state
fx 120 split
split_problems() {
  local n
  [ "$(created)" = 2 ] || echo "issues opened: $(created), expected 2"
  for n in 200 201; do
    [ "$(parent_of "$n")" = 120 ] || echo "#$n is not a sub-issue of #120 (parent $(parent_of "$n"))"
    ! grep -q 'priority:' <<<"$(labels_of "$n")" || echo "#$n has a priority label: $(labels_of "$n")"
  done
  [ -z "$(ai_requests)" ] || echo "AI requests opened: $(ai_requests)"
}
p=""
add ran_ok
add split_problems
expect "TC-007 the split of #120 of open request #89 opens two sub-issues of #120, without priority, and no AI request" "$p"

new_github
gh_issue 120 type:use-case OPEN null 'Show the position'
split_state
fx 120 split
p=""
add ran_ok
add split_problems
expect "TC-007 the split of a loose use case opens no AI request either" "$p"

echo "what an AI request says"
new_github
gh_issue 67 bug
followup 67 '{"id": "R1-01", "title": "Fix X", "kind": "improvement"}'
p=""
add ran_ok
add is "title of AI request #200" "$(title_of 200)" "$(title_of 201)"
add is "title of the follow-up #201" "$(title_of 201)" "[#67] Fix X"
expect "TC-008 the AI request of a follow-up has its work's title, [#67] Fix X" "$p"
B=$(body_of 200)
p=""
add has "the AI request's body" "$B" 'factory'
add has "the AI request's body" "$B" '#50([^0-9]|$)'
add has "the AI request's body" "$B" '#67([^0-9]|$)'
add has "the AI request's body" "$B" '#201([^0-9]|$)'
add has "the AI request's body" "$B" 'could'
add has "the AI request's body" "$B" 'improvement'
add has "the AI request's body" "$B" 'owner.*(change|relabel)|(change|relabel).*owner'
expect "TC-008 the AI request's body says the factory opened it, from PR #50 and #67, its work #201, priority could for an improvement, and the owner may change it" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
base_bug 140
B=$(body_of 200)
p=""
add ran_ok
add is "title of AI request #200" "$(title_of 200)" "Tests fail on main (blocks #140)"
add has "the AI request's body" "$B" 'factory'
add has "the AI request's body" "$B" 'base[ -]bug|tests fail on'
add has "the AI request's body" "$B" '#201([^0-9]|$)'
add has "the AI request's body" "$B" 'must'
add has "the AI request's body" "$B" 'owner.*(change|relabel)|(change|relabel).*owner'
add hasnt "the AI request's body" "$B" 'pull request|PR #'
expect "TC-008 the AI request of a base bug has its title, says why, its work #201, priority must, that the owner may change it, and names no PR" "$p"

echo "labels"
label_problems() { # label_problems <name>...: those that do not exist
  local l
  for l in "$@"; do jq -e --arg n "$l" 'any(.[]; .name == $n)' "$GH/labels.json" >/dev/null || echo "label $l does not exist"; done
}
new_github
gh_issue 67 bug
gh_issue 140 type:use-case,factory:implement
followup 67 '{"id": "R1-01", "title": "A bug", "kind": "bug"}' '{"id": "R1-02", "title": "An improvement", "kind": "improvement"}'
base_bug 140
p=""
add ran_ok
add label_problems type:ai-request priority:must priority:should priority:could
expect "TC-009 in a repository without them, opening AI requests creates type:ai-request, priority:must, priority:should and priority:could" "$p"

new_github
gh_labels type:ai-request priority:must priority:should priority:could type:technical base-bug
cp "$GH/labels.json" "$TMP/labels-before.json"
gh_issue 67 bug
gh_issue 140 type:use-case,factory:implement
followup 67 '{"id": "R1-01", "title": "A bug", "kind": "bug"}' '{"id": "R1-02", "title": "An improvement", "kind": "improvement"}'
base_bug 140
mine() { jq -c '[.[] | select(.name | test("^(type:ai-request|priority:.*)$"))] | sort_by(.name)' "$1"; }
p=""
add ran_ok
add is "the four labels" "$(mine "$GH/labels.json")" "$(mine "$TMP/labels-before.json")"
expect "TC-009 existing labels keep the colour and description their owner gave them" "$p"

new_github
gh_labels type:ai-request priority:must priority:could
gh_issue 67 bug
followup 67 '{"id": "R1-01", "title": "A bug", "kind": "bug"}'
p=""
add ran_ok
add label_problems priority:should
add is "labels of AI request #200" "$(labels_of 200)" "priority:should,type:ai-request"
expect "TC-009 the one label missing among the four, priority:should, is created when an AI request needs it" "$p"

new_github
gh_labels type:ai-request type:technical
gh_issue 67 bug
touch "$GH/refuse-label-create"
followup 67 '{"id": "R1-01", "title": "An improvement", "kind": "improvement"}'
MAX=1 pass --dry-run
p=""
add ran_ok
add is "labels of AI request #200" "$(labels_of 200)" "type:ai-request"
add is "parent of the follow-up #201" "$(parent_of 201)" "200"
add pass_ok
add has "the summary" "$(cat "$GH/sout")" '^ai-request #200: no priority'
expect "TC-009 when priority:could cannot be created, the AI request is opened with type:ai-request and the summary shows no priority" "$p"

echo "the owner's priority stays"
owner_relabels() { # an AI request opened should by the factory, its work, an owner request without priority, a use case
  new_github
  gh_issue 67 bug
  gh_issue 300 type:request
  gh_issue 3001 type:use-case OPEN 300
  followup 67 '{"id": "R1-01", "title": "A bug", "kind": "bug"}'
}
owner_relabels
relabel 200 type:ai-request,priority:could
: >"$GH/calls"
pass
gh_issue 68 bug
followup 68 '{"id": "R2-01", "title": "Another one", "kind": "improvement"}'
gh_issue 141 type:use-case,factory:implement
base_bug 141
pass
p=""
add pass_ok
add is "labels of AI request #200" "$(labels_of 200)" "priority:could,type:ai-request"
add priority_writes
expect "TC-010 an AI request relabelled could by the owner keeps exactly type:ai-request and priority:could after later passes and runs" "$p"
no_priority() { # issues that carry a priority label but are no AI request
  jq -r '.[] | select((.labels | index("type:ai-request")) | not) | select(any(.labels[]; startswith("priority:"))) | "#\(.number) has \(.labels | join(","))"' "$GH/issues.json"
}
p=""
add no_priority
expect "TC-010 the owner request without priority, use cases, base bugs and follow-ups never get a priority label" "$p"

owner_relabels
relabel 200 type:ai-request
: >"$GH/calls"
pass
pass
p=""
add pass_ok
add is "labels of AI request #200" "$(labels_of 200)" "type:ai-request"
add priority_writes
expect "TC-010 an AI request whose priority label the owner removed stays without priority" "$p"

echo "factory supervise --dry-run"
dry_fixture() { # owner request #118 must with #1181 ready; base bug #133 of AI request #130 (must); AI request #131 wont, work #132
  new_github
  gh_issue 118 type:request,priority:must
  gh_issue 1181 type:use-case OPEN 118
  gh_issue 130 type:ai-request,priority:must OPEN null 'Tests fail on main (blocks #99)' $'Opened by the agent factory.\n<!-- factory-priority: must -->'
  gh_issue 133 base-bug,type:technical OPEN 130 'Tests fail on main (blocks #99)'
  gh_issue 131 type:ai-request,priority:wont OPEN null '[#67] Fix X' $'Opened by the agent factory.\n<!-- factory-priority: should -->'
  gh_issue 132 type:technical OPEN 131 '[#67] Fix X'
}
dry_fixture
pass --dry-run
p=""
add pass_ok
add says 'ai-request #131: wont, set by the owner'
add queue_is '#133 (base bug), #1181 (must)'
add not_launched 132 "priority won't"
add no_writes
add is "issues launched" "$(launched)" ""
expect "TC-017 --dry-run shows the owner's wont on #131, the base bug first, #132 not launched with priority won't, and writes nothing" "$p"

new_github
gh_issue 118 type:request,priority:must
gh_issue 1181 type:use-case OPEN 118
pass --dry-run
p=""
add pass_ok
add hasnt "the summary" "$(cat "$GH/sout")" '^ai-request '
expect "TC-017 a dry run with no AI request prints no AI request line" "$p"

dry_fixture
pass --dry-run
cp "$GH/sout" "$TMP/dry.out"
pass
ai_lines() { grep -E '^(ai-request |queue:)' "$1" | sed 's/^queue: [^;]*; /queue: /'; }
p=""
add pass_ok
add is "the AI request and queue lines of a real pass" "$(ai_lines "$GH/sout")" "$(ai_lines "$TMP/dry.out")"
expect "TC-017 a real pass shows the same AI request and queue lines as the dry run" "$p"

echo "two passes after the owner relabels an AI request"
new_github
gh_issue 118 type:request,priority:should
gh_issue 1181 type:use-case OPEN 118
gh_issue 1182 type:use-case OPEN 118
gh_issue 67 bug
followup 67 '{"id": "R1-01", "title": "A bug", "kind": "bug"}'
relabel 200 type:ai-request,priority:could
pass
first=$(launched)
p=""
add pass_ok
add is "launched by the first pass" "$first" "1181"
add not_launched 201 'request #118 comes first'
add says 'ai-request #200: could, set by the owner'
close_issue 1181 # developed and merged before the next pass
: >"$GH/calls"
pass
add pass_ok
add is "launched by the second pass" "$(launched)" "1182"
add not_launched 201 'request #118 comes first'
add says 'ai-request #200: could, set by the owner'
add is "labels of AI request #200" "$(labels_of 200)" "priority:could,type:ai-request"
expect "TC-018 pass after pass, the owner's use cases go first, #200's work waits, and #200 stays could, set by the owner" "$p"

echo "a full run that finds the base branch failing"
RUN=$TMP/run
git init -q --bare "$TMP/origin.git"
mkdir -p "$RUN/src"
(
  cd "$RUN" || exit 1
  G init -q -b main && echo base >src/base.txt && G add -A && G commit -q -m init
  G remote add origin "$TMP/origin.git" && G push -q origin main
  "$ROOT/install.sh" --from "$ROOT" --target "$RUN" >/dev/null
  cat >.factory/config.sh <<'EOF'
FACTORY_BASE_BRANCH=main
FACTORY_REQUIRED_TOOLS=()
FACTORY_CODE_PATHS=("src/**")
FACTORY_TEST_FILE_PATTERN='\.test\.sh$'
project_tests() { echo "BASE-SUITE-FAILS"; return 1; }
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
new_github
ISSUE_FULL=$(fresh_issue)
gh_issue "$ISSUE_FULL" type:use-case OPEN null 'Add items to the cart' 'As a shopper I want to add items.'
full_run "$ISSUE_FULL"
AI=$(ai_requests)
BUG=$(jq -r '[.[] | select(.labels | index("base-bug")) | .number][0] // empty' "$GH/issues.json")
waits_on() { # waits_on [issue]: the last stop marker on the issue (the full run's issue by default)
  jq -r --argjson n "${1:-$ISSUE_FULL}" '.[] | select(.number == $n) | .comments[] | .body' "$GH/issues.json" | sed -nE 's/.*<!-- factory-stop (\{.*\}) -->.*/\1/p' | tail -1
}
full_problems() {
  [ -n "$AI" ] || { echo "no AI request was opened; the run said:"; tail -8 "$GH/run.log"; return; }
  [ "$(labels_of "$AI")" = "priority:must,type:ai-request" ] || echo "AI request #$AI is labelled $(labels_of "$AI")"
  [ -n "$BUG" ] && [ "$(parent_of "$BUG")" = "$AI" ] || echo "the base bug (#${BUG:-none}) is not a sub-issue of AI request #$AI"
  [ "$(waits_on | jq -r '"\(.reason) \(.waiting_on)"' 2>/dev/null)" = "base-bug $BUG" ] || echo "#$ISSUE_FULL does not wait for #$BUG: $(waits_on)"
}
p=""
add full_problems
expect "TC-019 a run of #$ISSUE_FULL on a failing base branch opens an AI request must holding the base bug, and #$ISSUE_FULL waits for the base bug" "$p"
MAX=2 pass
p=""
add pass_ok
add says "ai-request #${AI:-?}: must, set by the factory"
expect "TC-019 the next supervisor pass shows the AI request must, set by the factory" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
touch "$GH/refuse-create-ai"
base_bug 140
p=""
[ "$(cat "$GH/rc")" != 0 ] || p+="the run went on although the AI request could not be opened"$'\n'
add has "the run's output" "$(cat "$GH/out")" 'could not open the AI request|AI request could not be opened'
add is "issues opened" "$(created)" 0
expect "TC-019 when the AI request of a base bug cannot be opened, the run stops saying so and opens nothing" "$p"

new_github
gh_issue 67 bug
touch "$GH/refuse-create-ai"
followup 67 '{"id": "R1-01", "title": "Fix X", "kind": "bug"}'
p=""
add ran_ok
add is "issues opened" "$(created)" 0
add has "followups.md" "$(cat "$GH/change/followups.md")" '^Issue creation failed:'
expect "TC-019 when the AI request of a follow-up cannot be opened, the failure is recorded in followups.md and the run goes on" "$p"

new_github
gh_issue 67 bug
touch "$GH/refuse-create-work"
followup 67 '{"id": "R1-01", "title": "Fix X", "kind": "bug"}'
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:should,type:ai-request - "
add has "followups.md" "$(cat "$GH/change/followups.md")" '^Issue creation failed:'
expect "TC-019 when the work cannot be opened, the AI request stays open with no work and the failure is recorded" "$p"

echo "#92: the issues the factory opens wait for the queue"
run_labels() { # run_labels <issue>: calls that put ai-dev or a factory:* label on any issue but <issue>
  grep -E '^issue (edit|create) ' "$GH/calls" | grep -E -- "(--add-label|--label|-l) ([^ ]*,)?(ai-dev|factory:)" |
    grep -vE "^issue edit $1 " | sed 's/^/run label: /'
}
new_github
gh_issue 140 type:use-case,factory:implement
base_bug 140
p=""
add ran_ok
add is "labels of AI request #200" "$(labels_of 200)" "priority:must,type:ai-request"
add is "labels of the base bug #201" "$(labels_of 201)" "base-bug,type:technical"
add is "parent of the base bug #201" "$(parent_of 201)" "200"
add run_labels 140
add stopped_waiting_on 201
expect "#92 TC-014 a base bug is opened with base-bug and type:technical only, under an AI request must, no run label, and #140 waits for it" "$p"

new_github
echo '[]' >"$GH/labels.json"
gh_issue 140 type:use-case,factory:implement
base_bug 140
p=""
add ran_ok
add is "labels of the base bug #201" "$(labels_of 201)" "base-bug,type:technical"
add stopped_waiting_on 201
expect "#92 TC-014 in a repository without ai-dev or any other label, the base bug is opened all the same and #140 waits for it" "$p"

new_github
gh_issue 149 type:ai-request,priority:must
gh_issue 150 base-bug,type:technical OPEN 149
gh_issue 141 type:use-case,factory:implement
base_bug 141
p=""
add ran_ok
add is "issues opened" "$(created)" 0
add run_labels 141
add stopped_waiting_on 150
expect "#92 TC-014 with a base bug open, nothing is opened or labelled and the run waits for it" "$p"

split_comment() { # the factory's comment on #120 that lists its sub-issues
  jq -r '[.[] | select(.number == 120) | .comments[] | .body | select(test("#200([^0-9]|$)"))] | last // ""' "$GH/issues.json"
}
new_github
gh_issue 89 type:request,priority:should
gh_issue 120 type:use-case OPEN 89 'Show the position'
split_state
fx 120 split
p=""
add ran_ok
add is "labels of the sub-issue #200" "$(labels_of 200)" "type:technical"
add is "labels of the sub-issue #201" "$(labels_of 201)" "type:technical"
add is "parents of the sub-issues" "$(parent_of 200) $(parent_of 201)" "120 120"
add run_labels 120
expect "#92 TC-016 the split of #120 opens two sub-issues of #120 labelled type:technical only: no ai-dev, stage or priority label" "$p"
C=$(split_comment)
p=""
add has "the split comment on #120" "$C" "supervisor.{0,2}s queue"
add has "the split comment on #120" "$C" 'dispatch'
add hasnt "the split comment on #120" "$C" 'ai-dev'
add hasnt "the split comment on #120" "$C" '(add|put|apply)[^.]{0,30}label'
expect "#92 TC-016 the split comment says the sub-issues are launched by the supervisor's queue or by dispatch, and asks for no label" "$p"

new_github
gh_issue 120 type:use-case OPEN null 'Show the position'
split_state
touch "$GH/refuse-link"
fx 120 split
p=""
add ran_ok
add is "labels of the sub-issues" "$(labels_of 200) $(labels_of 201)" "type:technical type:technical"
add run_labels 120
expect "#92 TC-016 when the sub-issue links are refused, no label is added to the sub-issues instead" "$p"

# The pull request stage of #92; its body is not under test.
open_pr() { pr_body() { echo 'The pull request body.'; }; advance() { :; }; stage_pr; }
pr_fixture() { # pr_fixture <title>: issue #92 at the pr stage
  new_github
  gh_issue 92 type:use-case,factory:pr OPEN null "$1"
  jq -n '{issue: 92, stage: "pr", round: 0, series_start: 0, pr: ""}' >"$GH/state.json"
}
pr_title() { cat "$GH/pr-title" 2>/dev/null; }
pr_fixture 'Do X'
FACTORY_LABEL=foo fx 92 open_pr
p=""
add ran_ok
add is "title of the pull request" "$(pr_title)" "ai-dev #92: Do X"
expect "#92 TC-022 with FACTORY_LABEL=foo, the pull request of #92 is titled ai-dev #92: Do X" "$p"
pr_fixture 'Do X'
fx 92 open_pr
p=""
add ran_ok
add is "title of the pull request" "$(pr_title)" "ai-dev #92: Do X"
expect "#92 TC-022 without FACTORY_LABEL, the title is the same" "$p"
# shellcheck disable=SC2016 # a literal $HOME in the title
pr_fixture 'Fix "quotes" & $HOME'
FACTORY_LABEL=foo fx 92 open_pr
p=""
add ran_ok
# shellcheck disable=SC2016
add is "title of the pull request" "$(pr_title)" 'ai-dev #92: Fix "quotes" & $HOME'
expect "#92 TC-022 a title with special characters is kept as it is after ai-dev #92:" "$p"

echo "#143: a rerun reuses the AI request of a base bug whose creation failed"
# The body open_ai_request gives the AI request of a base bug, here for change #139; a fixture changes its marker.
MUST_BODY=$'The agent factory opened this AI request for work of its own: the whole test suite fails on `main`, which blocks #139; its work is the base bug that fixes it.\n\n**Priority:** `priority:must`, given by the factory because a base bug blocks #139 in the factory. The owner may change or remove the priority label: the factory never changes it again.\n\n<!-- factory-priority: must -->'
SHOULD_BODY=${MUST_BODY//priority:must/priority:should}
SHOULD_BODY=${SHOULD_BODY//factory-priority: must/factory-priority: should}
empty_ai() { # empty_ai <number> [labels] [OPEN|CLOSED] [body]: an AI request opened for a base bug that was never opened
  gh_issue "$1" "${2:-type:ai-request,priority:must}" "${3:-OPEN}" null 'Tests fail on main (blocks #139)' "${4:-$MUST_BODY}"
}
issue_state() { jq -c --argjson n "$1" '.[] | select(.number == $n) | {title, body, labels: (.labels | sort), state}' "$GH/issues.json"; }
children_of() { jq -r --argjson n "$1" '[.[] | select(.parent == $n) | .number] | join(" ")' "$GH/issues.json"; }
edits_of() { grep -E "^issue edit $1( |$)" "$GH/calls" | sed 's/^/edit call: /'; }

new_github
gh_issue 140 type:use-case,factory:implement
touch "$GH/refuse-create-work-once"
base_bug 140
first_rc=$(cat "$GH/rc")
first_ai=$(ai_requests)
base_bug 140
p=""
[ "$first_rc" != 0 ] || p+="the first attempt went on although the base bug could not be opened"$'\n'
add is "AI requests after the failed attempt" "$first_ai" "200"
add ran_ok
add is "issues opened by both attempts (number, labels, parent)" "$(opened | tr '\n' ' ')" \
  "200 priority:must,type:ai-request - 201 base-bug,type:technical 200 "
add stopped_waiting_on 201
expect "#143 TC-001 after the base bug's creation failed, the rerun opens base bug #201 under AI request #200, no second AI request, and waits on #201" "$p"
p=""
add is "title of AI request #200" "$(title_of 200)" "Tests fail on main (blocks #140)"
add has "the body of AI request #200" "$(body_of 200)" '^Work: #201$'
add is "labels of AI request #200" "$(labels_of 200)" "priority:must,type:ai-request"
expect "#143 TC-002 the reused AI request #200 has the base bug's title, names #201 in its body and keeps exactly priority:must and type:ai-request" "$p"

new_github
gh_issue 141 type:use-case,factory:implement
empty_ai 200
echo 201 >"$GH/next"
base_bug 141
p=""
add ran_ok
add is "parent of the base bug #201" "$(parent_of 201)" "200"
add is "title of AI request #200" "$(title_of 200)" "Tests fail on main (blocks #141)"
add is "title of the base bug #201" "$(title_of 201)" "Tests fail on main (blocks #141)"
add has "the body of AI request #200" "$(body_of 200)" '^Work: #201$'
add is "labels of AI request #200" "$(labels_of 200)" "priority:must,type:ai-request"
expect "#143 TC-002 another change reusing empty AI request #200 retitles it like its base bug #201, names #201 and keeps its labels" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
touch "$GH/refuse-create-work"
base_bug 140
base_bug 140
second_rc=$(cat "$GH/rc")
second_ai=$(ai_requests)
rm -f "$GH/refuse-create-work"
base_bug 140
p=""
[ "$second_rc" != 0 ] || p+="the second attempt went on although the base bug could not be opened"$'\n'
add is "AI requests after two failed attempts" "$second_ai" "200"
add ran_ok
add is "AI requests after the third run" "$(ai_requests)" "200"
add is "parent of the base bug #201" "$(parent_of 201)" "200"
add is "labels of the base bug #201" "$(labels_of 201)" "base-bug,type:technical"
add stopped_waiting_on 201
expect "#143 TC-003 when the base bug fails twice, only AI request #200 exists and the third run opens the base bug under #200" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
empty_ai 205 # listed before #200
empty_ai 200
echo 206 >"$GH/next"
before=$(issue_state 205)
base_bug 140
p=""
add ran_ok
add is "AI requests" "$(ai_requests)" "205 200"
add is "parent of the base bug #206" "$(parent_of 206)" "200"
add is "AI request #205" "$(issue_state 205)" "$before"
add is "sub-issues of #205" "$(children_of 205)" ""
expect "#143 TC-004 of empty AI requests #205 and #200, listed in that order, the base bug goes under #200 and #205 is untouched" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
empty_ai 200 type:ai-request,priority:must,priority:could
echo 201 >"$GH/next"
base_bug 140
p=""
add ran_ok
add is "AI requests" "$(ai_requests)" "200"
add is "parent of the base bug #201" "$(parent_of 201)" "200"
add is "labels of AI request #200" "$(labels_of 200)" "priority:could,priority:must,type:ai-request"
expect "#143 TC-005 empty AI request #200 the owner also labelled priority:could is reused and keeps its three labels" "$p"

not_reused() { # not_reused <what> <labels> <OPEN|CLOSED> <body> [sub-issue]: AI request #180 is not eligible
  new_github
  gh_issue 140 type:use-case,factory:implement
  empty_ai 180 "$2" "$3" "$4"
  [ -z "${5:-}" ] || gh_issue "$5" type:technical OPEN 180 'Fix the cart'
  local before
  before=$(issue_state 180)
  base_bug 140
  p=""
  add ran_ok
  add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:must,type:ai-request - 201 base-bug,type:technical 200 "
  add is "AI request #180" "$(issue_state 180)" "$before"
  add stopped_waiting_on 201
  expect "#143 TC-006 an AI request $1 is not reused: a new AI request #200 holds the base bug #201 and #180 is unchanged" "$p"
}
not_reused "whose factory priority is should" type:ai-request,priority:should OPEN "$SHOULD_BODY"
not_reused "without priority label or factory priority" type:ai-request OPEN $'Opened by the owner for the factory.'
not_reused "whose body names work #170" type:ai-request,priority:must OPEN "$MUST_BODY"$'\n\nWork: #170'
not_reused "with a sub-issue #181" type:ai-request,priority:must OPEN "$MUST_BODY" 181
not_reused "that is closed" type:ai-request,priority:must CLOSED "$MUST_BODY"

new_github
gh_issue 141 type:use-case,factory:implement
empty_ai 149
gh_issue 150 base-bug,type:technical
before=$(issue_state 149)
base_bug 141
p=""
add ran_ok
add is "issues opened" "$(created)" 0
add is "AI request #149" "$(issue_state 149)" "$before"
add edits_of 149
add stopped_waiting_on 150
expect "#143 TC-007 with base bug #150 open and empty AI request #149, nothing is opened, #149 is untouched and the run waits on #150" "$p"

new_github
gh_issue 140 type:use-case,factory:implement
base_bug 140
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:must,type:ai-request - 201 base-bug,type:technical 200 "
add stopped_waiting_on 201
expect "#143 TC-008 with no open base bug and no empty AI request, a new AI request #200 holds the new base bug #201" "$p"

echo "#144: a base bug is linked to its AI request before the run can stop"
# Full runs of changes on fresh issues (each its own branch), on the failing base branch of the full run above.
base_bugs() { jq -r '[.[] | select(.labels | index("base-bug")) | .number] | join(" ")' "$GH/issues.json"; }
first_call() { grep -nE -- "$1" "$GH/calls" | head -1 | cut -d: -f1; } # first_call <regex>: its line in the calls
run_failed() { [ "$(cat "$GH/rc")" != 0 ] || { echo "the run exited 0 although a write after the link was refused:"; tail -5 "$GH/run.log"; }; }
run_ok() { [ "$(cat "$GH/rc")" = 0 ] || { echo "the run exited with $(cat "$GH/rc"):"; tail -8 "$GH/run.log"; }; }
# order_problems <AI request> <base bug> <change>: the base bug is created, then named in the AI request's body and
# linked as its sub-issue, with no other write in between, and the stop comment on the change comes after both.
order_problems() {
  local ai=$1 bug=$2 change=$3 created named linked last stop between
  created=$(first_call '^issue create .*--label base-bug( |$)')
  named=$(first_call "^issue edit $ai .*Work: #$bug")
  linked=$(first_call "^api -X POST [^ ]*issues/$ai/sub_issues .*sub_issue_id=")
  [ -n "$created" ] && [ -n "$named" ] && [ -n "$linked" ] ||
    { printf 'missing call (creation line %s, body edit line %s, link line %s):\n%s\n' "${created:-none}" "${named:-none}" "${linked:-none}" "$(cat "$GH/calls")"; return; }
  [ "$named" -gt "$created" ] || echo "AI request #$ai names #$bug (line $named) before the base bug is created (line $created)"
  [ "$linked" -gt "$created" ] || echo "#$bug is linked (line $linked) before it is created (line $created)"
  last=$((named > linked ? named : linked))
  between=$(sed -n "$((created + 1)),$((last - 1))p" "$GH/calls" |
    grep -E '^(issue (comment|edit|close|create)|label (create|edit|delete)|workflow run)( |$)|^api (-X|--method) (POST|PATCH|PUT|DELETE) ' |
    grep -vE "^issue edit $ai " | grep -vE "^api -X POST [^ ]*issues/$ai/sub_issues ")
  [ -z "$between" ] || printf 'writes between the creation of #%s and its link:\n%s\n' "$bug" "$between"
  between=$(sed -n "$((created + 1)),$((last - 1))p" "$GH/calls" | grep -E "^issue (edit|comment|close) $bug( |$)")
  [ -z "$between" ] || printf 'edits of the base bug #%s before its link:\n%s\n' "$bug" "$between"
  stop=$(sed -n "$((created + 1)),\$p" "$GH/calls" | grep -nE "^issue comment $change( |$)" | head -1 | cut -d: -f1)
  [ -n "$stop" ] || { echo "no stop comment on #$change after the base bug was created"; return; }
  [ $((created + stop)) -gt "$last" ] || echo "the stop comment on #$change (line $((created + stop))) comes before the link (line $last)"
}

new_github
ISSUE_REFUSED=$(fresh_issue)
gh_issue "$ISSUE_REFUSED" type:use-case OPEN null 'Add items to the cart' 'As a shopper I want to add items.'
touch "$GH/refuse-writes-after-link"
full_run "$ISSUE_REFUSED"
p=""
add run_failed
add is "the stop marker on #$ISSUE_REFUSED" "$(waits_on "$ISSUE_REFUSED")" ""
expect "#144 TC-001 when the first write after the link is refused, the run of #$ISSUE_REFUSED exits non-zero without its waiting stop" "$p"
p=""
add is "AI requests" "$(ai_requests)" "200"
add is "base bugs" "$(base_bugs)" "201"
add has "the body of AI request #200" "$(body_of 200)" '^Work: #201$'
add is "parent of the base bug #201" "$(parent_of 201)" "200"
expect "#144 TC-001 the stopped run already named base bug #201 in new AI request #200 and made it its sub-issue" "$p"

rm -f "$GH/refuse-writes-after-link"
full_run "$ISSUE_REFUSED"
p=""
add run_ok
add is "AI requests after the rerun" "$(ai_requests)" "200"
add is "base bugs after the rerun" "$(base_bugs)" "201"
add is "parent of the base bug #201" "$(parent_of 201)" "200"
add is "the stop marker on #$ISSUE_REFUSED" "$(waits_on "$ISSUE_REFUSED" | jq -r '"\(.reason) \(.waiting_on)"' 2>/dev/null)" "base-bug 201"
expect "#144 TC-004 the rerun opens no base bug and no AI request, #201 stays the sub-issue of #200 and #$ISSUE_REFUSED waits for it" "$p"

new_github
ISSUE_REUSE=$(fresh_issue)
gh_issue "$ISSUE_REUSE" type:use-case OPEN null 'Add items to the cart' 'As a shopper I want to add items.'
empty_ai 150
before_labels=$(labels_of 150)
touch "$GH/refuse-writes-after-link"
full_run "$ISSUE_REUSE"
p=""
add run_failed
add is "AI requests" "$(ai_requests)" "150"
add has "the body of AI request #150" "$(body_of 150)" '^Work: #200$'
add is "title of AI request #150" "$(title_of 150)" "$(title_of 200)"
add is "title of the base bug #200" "$(title_of 200)" "Tests fail on main (blocks #$ISSUE_REUSE)"
add is "parent of the base bug #200" "$(parent_of 200)" "150"
add is "labels of AI request #150" "$(labels_of 150)" "$before_labels"
expect "#144 TC-002 the stopped run reused empty AI request #150: no second one, #150 titled and naming base bug #200, its sub-issue, labels unchanged" "$p"

new_github
ISSUE_NEW_AI=$(fresh_issue)
gh_issue "$ISSUE_NEW_AI" type:use-case OPEN null 'Add items to the cart' 'As a shopper I want to add items.'
full_run "$ISSUE_NEW_AI"
p=""
add run_ok
add order_problems 200 201 "$ISSUE_NEW_AI"
expect "#144 TC-003 with a new AI request #200, base bug #201 is created, then named and linked, with no write between, before the stop comment on #$ISSUE_NEW_AI" "$p"

new_github
ISSUE_REUSED_AI=$(fresh_issue)
gh_issue "$ISSUE_REUSED_AI" type:use-case OPEN null 'Add items to the cart' 'As a shopper I want to add items.'
empty_ai 150
full_run "$ISSUE_REUSED_AI"
p=""
add run_ok
add order_problems 150 200 "$ISSUE_REUSED_AI"
expect "#144 TC-003 with reused AI request #150, base bug #200 is created, then named and linked, with no write between, before the stop comment on #$ISSUE_REUSED_AI" "$p"

new_github
ISSUE_NO_LINK=$(fresh_issue)
gh_issue "$ISSUE_NO_LINK" type:use-case OPEN null 'Add items to the cart' 'As a shopper I want to add items.'
touch "$GH/refuse-link"
full_run "$ISSUE_NO_LINK"
p=""
add run_ok
add has "the run's output" "$(cat "$GH/run.log")" 'could not make #201 a sub-issue of #200'
add has "the body of the base bug #201" "$(body_of 201)" 'Part of #200\.'
add is "parent of the base bug #201" "$(parent_of 201)" "-"
add is "the stop marker on #$ISSUE_NO_LINK" "$(waits_on "$ISSUE_NO_LINK" | jq -r '"\(.reason) \(.waiting_on)"' 2>/dev/null)" "base-bug 201"
add has "the labels of #$ISSUE_NO_LINK" "$(labels_of "$ISSUE_NO_LINK")" 'factory:waiting'
expect "#144 TC-005 when the link is refused, the failure is logged, #201 says Part of #200 and the run of #$ISSUE_NO_LINK still stops waiting for it" "$p"

echo "#145: an AI request is created once, without its priority label only when the label is missing"
ai_creates() { # the calls that create an AI request, one per line
  grep -E '^issue create ' "$GH/calls" | grep -E -- '(--label|-l) ([^ ]*,)?type:ai-request(,| |$)'
}
creates_are() { # creates_are <n>: exactly n calls create an AI request
  local c
  c=$(ai_creates | grep -c .)
  [ "$c" = "$1" ] || printf '%s calls create an AI request, expected %s:\n%s\n' "$c" "$1" "$(ai_creates)"
}
with_priority() { # with_priority <priority>: every AI request creation carries priority:<priority>
  local line
  while IFS= read -r line; do
    grep -qE -- "(--label|-l) ([^ ]*,)?priority:$1(,| |\$)" <<<"$line" || printf 'an AI request creation without priority:%s:\n%s\n' "$1" "$line"
  done < <(ai_creates)
}
without_priority() { # no AI request creation carries a priority label
  local w
  w=$(ai_creates | grep -E -- '(--label|-l) ([^ ]*,)?priority:')
  [ -z "$w" ] || printf 'an AI request creation with a priority label:\n%s\n' "$w"
}
failed() { [ "$(cat "$GH/rc")" != 0 ] || { echo "open_ai_request returned success:"; cat "$GH/out"; }; }
no_number() { hasnt "the output of open_ai_request" "$(cat "$GH/out")" 'issues/[0-9]+'; }
open_ai() { fx 140 open_ai_request "$1" "the test asks" "a test needs it" "[#67] Fix X"; } # open_ai <priority>

new_github
gh_labels type:ai-request priority:should
touch "$GH/refuse-create-ai"
open_ai should
p=""
add failed
add no_number
add creates_are 1
add with_priority should
expect "#145 TC-001 with priority:should present and the creation failing, open_ai_request fails, outputs no number and creates once, with priority:should" "$p"

new_github
gh_labels type:ai-request priority:should
touch "$GH/fail-after-create-ai"
open_ai should
p=""
add creates_are 1
add with_priority should
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:should,type:ai-request - "
expect "#145 TC-002 when GitHub creates #200 and then fails, no second creation is made: #200 with priority:should is the only issue" "$p"

missing_could() { # priority:could missing and impossible to create, the labels readable
  new_github
  gh_labels type:ai-request
  touch "$GH/refuse-label-create"
}
missing_could
open_ai could
p=""
add ran_ok
add creates_are 1
add without_priority
add has "the output of open_ai_request" "$(cat "$GH/out")" 'issues/200$'
add is "labels of AI request #200" "$(labels_of 200)" "type:ai-request"
expect "#145 TC-003 with priority:could missing, uncreatable and the labels readable, the AI request #200 is created once, labelled type:ai-request only" "$p"
open_ai could
p=""
add ran_ok
add creates_are 2
add is "AI requests" "$(ai_requests)" "200 201"
expect "#145 TC-003 a second call in the same state creates once more, no retry: two creations for two AI requests" "$p"

missing_could
touch "$GH/refuse-create-ai"
open_ai could
p=""
add failed
add no_number
add creates_are 1
expect "#145 TC-004 with priority:could missing and the creation failing, open_ai_request fails after a single creation" "$p"

new_github
gh_labels type:ai-request
touch "$GH/refuse-label-create" "$GH/refuse-label-list"
open_ai should
p=""
add creates_are 1
add with_priority should
expect "#145 TC-005 when the labels cannot be read, priority:should counts as existing: one creation carrying priority:should" "$p"

new_github
gh_labels type:ai-request priority:should
touch "$GH/refuse-label-list" "$GH/refuse-create-ai"
open_ai should
p=""
add failed
add creates_are 1
expect "#145 TC-006 with the labels unreadable and the creation failing, open_ai_request fails after a single creation" "$p"

new_github
gh_labels type:ai-request priority:must
echo 207 >"$GH/next"
open_ai must
p=""
add ran_ok
add creates_are 1
add has "the output of open_ai_request" "$(cat "$GH/out")" 'issues/207$'
add is "labels of AI request #207" "$(labels_of 207)" "priority:must,type:ai-request"
expect "#145 TC-007 with priority:must present, the AI request #207 is created once with priority:must and type:ai-request, and its URL is output" "$p"

new_github
gh_labels type:ai-request priority:must
gh_issue 140 type:use-case,factory:implement
touch "$GH/refuse-create-ai"
base_bug 140
p=""
[ "$(cat "$GH/rc")" != 0 ] || p+="the run went on although the AI request could not be opened"$'\n'
add has "the run's output" "$(cat "$GH/out")" 'could not open the AI request|AI request could not be opened'
add creates_are 1
add is "issues opened" "$(created)" 0
expect "#145 TC-008 when the AI request of a base bug fails with priority:must present, the run stops saying so after one creation and opens no base bug" "$p"

new_github
gh_labels type:ai-request priority:should
gh_issue 67 bug
touch "$GH/refuse-create-ai"
followup 67 '{"id": "R1-01", "title": "Fix X", "kind": "bug"}'
p=""
add ran_ok
add creates_are 1
add is "issues opened" "$(created)" 0
add has "followups.md" "$(cat "$GH/change/followups.md")" '^Issue creation failed:'
expect "#145 TC-009 when the AI request of a follow-up fails with priority:should present, one creation, the failure is recorded, no work is opened and the run goes on" "$p"

new_github
gh_labels type:ai-request priority:must
gh_issue 140 type:use-case,factory:implement
touch "$GH/fail-after-create-ai"
base_bug 140
rm -f "$GH/fail-after-create-ai"
base_bug 140
p=""
add ran_ok
add is "AI requests" "$(ai_requests)" "200"
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:must,type:ai-request - 201 base-bug,type:technical 200 "
add stopped_waiting_on 201
expect "#145 TC-010 after GitHub created AI request #200 and then failed, the rerun reuses empty #200 for base bug #201, no second AI request" "$p"

new_github
gh_labels type:ai-request priority:must
gh_issue 140 type:use-case,factory:implement
touch "$GH/refuse-create-ai"
base_bug 140
rm -f "$GH/refuse-create-ai"
base_bug 140
p=""
add ran_ok
add is "issues opened (number, labels, parent)" "$(opened | tr '\n' ' ')" "200 priority:must,type:ai-request - 201 base-bug,type:technical 200 "
add stopped_waiting_on 201
expect "#145 TC-010 after a failed creation left no AI request, the rerun opens one AI request #200 with priority:must holding base bug #201" "$p"

# The entry belongs to a release after 1.2.4 (the base of #145): any section above "## 1.2.4",
# so later releases that add their own sections on top keep passing.
after_124=$(awk '/^## 1\.2\.4( |$)/ {exit} /^## / {on = 1} on' CHANGELOG.md)
p=""
grep -qiF 'no longer retried without its priority label' <<<"$after_124" ||
  p="no section above 1.2.4 in CHANGELOG.md says the AI request creation is no longer retried without its priority label"
expect "#145 TC-011 a CHANGELOG.md section above 1.2.4 says the creation of an AI request is no longer retried without its priority label" "$p"

echo "documentation"
# doc_problems <file> <text>: what the text lacks of the AI request rules
doc_problems() {
  local name=$1 text=$2
  [ -n "$text" ] || { echo "$name: not found"; return; }
  grep -qF 'type:ai-request' <<<"$text" || echo "$name does not mention type:ai-request"
  grep -qiE 'base[ -]bug.*must|must.*base[ -]bug' <<<"$text" || echo "$name does not say a base bug gets must"
  grep -iE 'should' <<<"$text" | grep -qiE '\bbug' || echo "$name does not say a bug gets should"
  grep -iE 'could' <<<"$text" | grep -iE 'improvement' | grep -qiE 'documentation' || echo "$name does not say an improvement or documentation gets could"
  grep -qiE 'owner (may|can) (change|relabel)' <<<"$text" || echo "$name does not say the owner may change the priority"
  grep -qiE 'factory never' <<<"$text" || echo "$name does not say the factory never changes it"
  grep -qiE 'base[ -]bugs? (goes|go|comes|come|is|are) (first|ahead|before)' <<<"$text" || echo "$name does not say a base bug goes first"
  grep -iE 'same priority' <<<"$text" | grep -qiE 'owner' || echo "$name does not say owner requests go first at the same priority"
}
p=$(doc_problems core/docs/WORKFLOW.md "$(cat core/docs/WORKFLOW.md)")
expect "TC-020 core/docs/WORKFLOW.md describes type:ai-request, the priorities the factory gives, the owner's change and the order" "$p"
p=$(doc_problems docs/OPERATING.md "$(cat docs/OPERATING.md)")
expect "TC-020 docs/OPERATING.md describes type:ai-request, the priorities the factory gives, the owner's change and the order" "$p"
# The glossary defines the terms; the full rules live in the two guides above.
# glossary_problems <text>: what the glossary lacks of the AI request terms
glossary_problems() {
  local text=$1 entry
  [ -n "$text" ] || { echo "docs/GLOSSARY.md: not found"; return; }
  entry=$(grep -E '^- \*\*AI request\*\*:' <<<"$text")
  [ -n "$entry" ] || { echo "docs/GLOSSARY.md does not define AI request"; return; }
  grep -qF 'type:ai-request' <<<"$entry" || echo "the AI request entry does not name type:ai-request"
  grep -qiE 'base[ -]bug' <<<"$entry" || echo "the AI request entry does not say it holds a base bug"
  grep -qiE 'follow-up' <<<"$entry" || echo "the AI request entry does not say it holds a follow-up"
  grep -qiE 'owner (may|can) (change|relabel)' <<<"$entry" || echo "the AI request entry does not say the owner may change the priority"
  grep -qiE '^- \*\*Base bug\*\*:.*(goes|comes) first' <<<"$text" || echo "docs/GLOSSARY.md does not say a base bug goes first"
}
p=$(glossary_problems "$(cat docs/GLOSSARY.md)")
expect "TC-020 docs/GLOSSARY.md defines AI request with its type, its work, the owner's change, and the base bug first" "$p"
# The entry belongs to the first release after 0.15.1: the sections above "## 0.15.1".
new=$(awk '/^## 0\.15\.1( |$)/ {exit} /^## / {on = 1} on' CHANGELOG.md)
p=""
grep -qiE 'ai[ -]request' <<<"$new" || p="CHANGELOG.md has no entry above 0.15.1 mentioning AI requests"
expect "TC-020 CHANGELOG.md has an entry above 0.15.1 for AI requests" "$p"
# #143: the entry belongs to the first release after 1.2.0, the sections above "## 1.2.0".
unreleased=$(awk '/^## 1\.2\.0( |$)/ {exit} /^## / {on = 1} on' CHANGELOG.md)
p=""
grep -iE 'AI request' <<<"$unreleased" | grep -iE 'base[ -]bug' >/dev/null ||
  p="CHANGELOG.md has no entry above 1.2.0 that mentions the AI request of a base bug"
expect "#143 TC-010 CHANGELOG.md has an entry above 1.2.0 about reusing the AI request of a base bug whose creation failed" "$p"
# #144 (TS-AIREQ-013): the order of the writes ships as patch release 1.2.2, its entry in a "## 1.2.2" section.
# #161 (TS-AIREQ-014): later releases keep passing; core/VERSION must be at least 1.2.2, not equal to it.
# release_problems <version> <changelog text>: one problem per line, nothing when the release is fine.
release_problems() {
  local version changelog=$2 patch
  version=$(tr -d '[:space:]' <<<"$1")
  if [ -z "$version" ]; then
    echo "core/VERSION is empty"
  elif [ "$(printf '%s\n%s\n' "$version" 1.2.2 | sort -V | head -n 1)" != 1.2.2 ]; then
    echo "core/VERSION is $version, below the minimum 1.2.2 (the patch release that links the base bug first)"
  fi
  patch=$(awk '/^## 1\.2\.2( |$)/ {on = 1; next} on && /^## / {exit} on' <<<"$changelog")
  grep -iE 'base[ -]bug' <<<"$patch" | grep -qiE 'sub-issue|link' ||
    echo "CHANGELOG.md has no 1.2.2 section that says the base bug is linked (made a sub-issue) of its AI request"
}
entry_122=$'## 1.2.2\n\n- A base bug is linked to its AI request (made its sub-issue) before the run can stop.\n'
older=$'## 1.2.1\n\n- Older fix.\n'
changelog_at() { printf '# Changelog\n\n## %s\n\n- Something new.\n\n%s\n%s' "$1" "$entry_122" "$older"; }
p=$(release_problems 1.2.2 "$(printf '# Changelog\n\n%s\n%s' "$entry_122" "$older")")
expect "#161 TC-001 version 1.2.2 with its 1.2.2 CHANGELOG section on top reports no problem" "$p"
p=$(release_problems 1.3.0 "$(changelog_at 1.3.0)")
expect "#161 TC-002 version 1.3.0 above the 1.2.2 section reports no problem (no literal 1.2.2 required)" "$p"
p=$(release_problems 1.2.10 "$(changelog_at 1.2.10)")
expect "#161 TC-003 version 1.2.10 is above 1.2.2 (numeric, not lexical, comparison): no problem" "$p"
p=$(release_problems 2.0.0 "$(changelog_at 2.0.0)")
expect "#161 TC-004 version 2.0.0 (major bump) above the 1.2.2 section reports no problem" "$p"
p=""
grep -qF 'minimum 1.2.2' <<<"$(release_problems 1.2.1 "$(changelog_at 1.2.1)")" ||
  p="version 1.2.1 reported no problem naming 1.2.2 as the minimum"
expect "#161 TC-005 version 1.2.1, below the release, reports a problem naming 1.2.2 as the minimum" "$p"
p=""
for v in 1.2.0 0.15.1; do
  grep -qF 'minimum 1.2.2' <<<"$(release_problems "$v" "$(changelog_at "$v")")" ||
    p+="version $v reported no problem naming 1.2.2 as the minimum"$'\n'
done
expect "#161 TC-006 versions 1.2.0 and 0.15.1, older releases, each report a problem" "$p"
p=""
grep -qF 'core/VERSION is empty' <<<"$(release_problems "" "$(changelog_at 1.3.0)")" ||
  p+="an empty version reported no problem"$'\n'
p+=$(release_problems $'1.3.0\n' "$(changelog_at 1.3.0)")
expect "#161 TC-007 an empty version is a problem; 1.3.0 with trailing whitespace is trimmed and passes" "$p"
p=""
grep -qF 'no 1.2.2 section' <<<"$(release_problems 1.3.0 $'# Changelog\n\n## 1.3.0\n\n- Something new.\n\n## 1.2.1\n\n- Older fix.\n')" ||
  p+="a CHANGELOG without a 1.2.2 section reported no problem"$'\n'
grep -qF 'no 1.2.2 section' <<<"$(release_problems 1.3.0 $'# Changelog\n\n## 1.3.0\n\n- Something new.\n\n## 1.2.2\n\n- Unrelated fix.\n\n## 1.2.1\n\n- A base bug is linked to its AI request.\n')" ||
  p+="a 1.2.2 section that does not say the base bug is linked reported no problem"$'\n'
expect "#161 TC-008 at version 1.3.0, a missing or unrelated 1.2.2 CHANGELOG entry is still reported" "$p"
p=$(release_problems "$(cat core/VERSION 2>/dev/null)" "$(cat CHANGELOG.md)")
old_pin='add is "core/'"VERSION\""
grep -qF "$old_pin" "$ROOT/tests/ai-requests.test.sh" &&
  p+=$'\n'"tests/ai-requests.test.sh still compares core/VERSION to 1.2.2 with equality"
expect "#161 TC-009 the real core/VERSION and CHANGELOG.md pass the release check, with no equality pin to 1.2.2 left" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
