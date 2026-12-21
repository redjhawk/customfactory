#!/usr/bin/env bash
# The priority migration of `factory update` (#94, FR-PRIOMIG): a project installed at 1.1.0 updates to the migration
# release 1.2.0; the update gives its owner requests a MoSCoW priority, removes ai-dev, opens AI requests for the
# factory's work outside any request and lists the loose issues. The real `factory update` runs a local release built
# from this repository; GitHub and the ranking agent are the boundaries, replaced by stubs. Offline.
set -uo pipefail
unset -v FACTORY_HOME FACTORY_LABEL FACTORY_EVENT FACTORY_PRIORITY_AGENT FACTORY_RANK_MODEL GH_TOKEN GITHUB_TOKEN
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
BIN=$TMP/bin
GH=$TMP/gh # the state of the fake GitHub; the stubs have this path written in them
mkdir -p "$BIN"
G() { git -c user.name=t -c user.email=t@t "$@"; }

# ---- the fake GitHub ----
# State in $GH: issues.json ([{number, title, body, labels: [names], state, parent, pr, comments}]; pr: true for a pull
# request, which `gh issue list` does not return), labels.json ([{name, color, description}]), next (the next issue
# number, 500 at first), runs.json (workflow runs). Every call is logged to calls; every call that changes something on
# GitHub is logged to changes (a call that changes nothing, such as creating a label that exists, is not). Like GitHub:
# adding a label that does not exist fails, and an issue that has a parent becomes the sub-issue of another only with
# replace_parent=true. `gh label delete`, `gh label edit` and an `api` DELETE or PATCH on labels/<name> really change
# labels.json, so a run that deletes or renames a label definition leaves it missing there. Switches: down (every
# call fails, as without network), unauth (every call fails, as without login), refuse-edit-<n> (editing issue n
# fails), refuse-link-<n> (making n a sub-issue fails), refuse-create (the titles, one per line, of the issues whose
# creation fails), refuse-bodies (every `gh issue list` or `gh issue view` that reads bodies fails), refuse-pr-list
# (every `gh pr list` fails with the file's text as its error). Without a github.com remote, a call without -R fails.
# A merged pull request has the state MERGED.
cat >"$BIN/gh" <<EOF
#!/usr/bin/env bash
S=$GH
EOF
cat >>"$BIN/gh" <<'EOF'
I=$S/issues.json L=$S/labels.json
all="$*"
printf '%s\n' "${all//$'\n'/\\n}" >>"$S/calls"
fail() { echo "$1" >&2; exit 1; }
changed() { printf '%s\n' "${all//$'\n'/\\n}" >>"$S/changes"; }
refused() { [ -e "$S/refuse-$1" ]; }
put() { jq "$@" "$I" >"$I.tmp" && mv "$I.tmp" "$I"; }
exists() { jq -e --argjson n "$1" 'any(.[]; .number == $n)' "$I" >/dev/null 2>&1; }
label_exists() { jq -e --arg n "$1" 'any(.[]; .name == $n)' "$L" >/dev/null; }
snapshot() { jq -c --argjson n "$1" '.[] | select(.number == $n) | [(.labels | sort), .title, .body, .state, .parent]' "$I"; }
VIEW='{number, title, body, state, labels: (.labels | map({name: .})), comments: (.comments // [] | map({body})),
  isPullRequest: (.pr // false), url: "https://github.com/owner/project/issues/\(.number)"}'
pick() { # pick <fields, comma-separated> <filter>
  local f=$1 q=$2 out
  out=$(cat)
  [ -z "$f" ] || out=$(jq --arg f "$f" 'def keep: with_entries(select(.key as $k | $f | split(",") | index($k))); if type == "array" then map(keep) else keep end' <<<"$out")
  if [ -n "$q" ]; then jq -r "$q" <<<"$out"; else printf '%s\n' "$out"; fi
}

[ ! -e "$S/down" ] || fail 'error connecting to api.github.com'
[ ! -e "$S/unauth" ] || fail 'You are not logged into any GitHub hosts. To log in, run: gh auth login'
[ "$1 ${2:-}" = "auth status" ] && { echo 'Logged in to github.com account owner'; exit 0; }
case " $all " in
  *" -R "*|*" --repo "*) ;;
  *) git remote -v 2>/dev/null | grep -q 'github\.com' || fail 'none of the git remotes configured for this repository point to a known GitHub host' ;;
esac

if [ "$1" = api ]; then
  shift
  method="" path="" filter="" fields=()
  while [ $# -gt 0 ]; do
    case $1 in
      -X|--method) method=$2; shift ;;
      -F|-f|--field|--raw-field) fields+=("$2"); shift ;;
      -q|--jq) filter=$2; shift ;;
      -H|--header|--hostname|--input) shift ;;
      -*) ;;
      *) [ -n "$path" ] || path=${1#/} ;;
    esac
    shift
  done
  [ -n "$method" ] || { if [ ${#fields[@]} -gt 0 ]; then method=POST; else method=GET; fi; }
  field() { local f; for f in "${fields[@]}"; do [[ $f != "$1="* ]] || echo "${f#"$1"=}"; done; }
  path=${path%%\?*}
  out='{}'
  if [[ $path =~ issues/([0-9]+)/parent$ ]]; then
    par=$(jq --argjson n "${BASH_REMATCH[1]}" '[.[] | select(.number == $n) | .parent][0] // empty' "$I")
    [ -n "$par" ] || fail 'gh: Not Found (HTTP 404)'
    out=$(jq -c --argjson n "$par" '.[] | select(.number == $n) | {id: (1000000 + .number), number, state: (.state | ascii_downcase)}' "$I")
  elif [[ $path =~ issues/([0-9]+)/sub_issues$ ]]; then
    n=${BASH_REMATCH[1]}
    if [ "$method" = GET ]; then
      out=$(jq -c --argjson n "$n" '[.[] | select(.parent == $n) | {id: (1000000 + .number), number}]' "$I")
    else
      id=$(field sub_issue_id); child=$((id - 1000000))
      exists "$child" || fail 'gh: Not Found (HTTP 404)'
      refused "link-$child" && fail 'gh: Resource not accessible by integration (HTTP 403)'
      has_parent=$(jq --argjson c "$child" '.[] | select(.number == $c) | .parent != null' "$I")
      [ "$has_parent" = false ] || [ "$(field replace_parent)" = true ] ||
        fail 'gh: Validation Failed: the issue already has a parent issue (HTTP 422)'
      put --argjson c "$child" --argjson p "$n" 'map(if .number == $c then .parent = $p else . end)'
      changed
    fi
  elif [[ $path =~ issues/([0-9]+)/sub_issue$ ]] && [ "$method" = DELETE ]; then
    id=$(field sub_issue_id); child=$((id - 1000000))
    put --argjson c "$child" --argjson p "${BASH_REMATCH[1]}" 'map(if .number == $c and .parent == $p then .parent = null else . end)'
    changed
  elif [[ $path =~ issues/([0-9]+)$ ]]; then
    exists "${BASH_REMATCH[1]}" || fail 'gh: Not Found (HTTP 404)'
    out=$(jq -c --argjson n "${BASH_REMATCH[1]}" '.[] | select(.number == $n) | {id: (1000000 + .number), number, title, body, state: (.state | ascii_downcase), labels: (.labels | map({name: .}))}' "$I")
  elif [[ $path =~ labels/([^/]+)$ ]] && { [ "${method^^}" = DELETE ] || [ "${method^^}" = PATCH ]; }; then
    lname=${BASH_REMATCH[1]//%3A/:}; lname=${lname//%3a/:}
    if [ "${method^^}" = DELETE ]; then
      jq --arg n "$lname" 'map(select(.name != $n))' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    else
      jq --arg n "$lname" --arg nn "$(field new_name)" 'map(if .name == $n and $nn != "" then .name = $nn else . end)' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    fi
    changed
  elif [ "$method" != GET ]; then
    changed
  fi
  if [ -n "$filter" ]; then jq -r "$filter" <<<"$out"; else printf '%s\n' "$out"; fi
  exit 0
fi

sub="$1 ${2:-}"
shift 2
num=""
if [[ ${1:-} =~ ^#?[0-9]+$ ]]; then num=${1#\#}; shift; fi
title="" body="" has_body=0 jsonf="" filter="" state=open labels=() removes=() name="" newname="" color="" desc="" force=0
if [[ $sub == "label create" || $sub == "label edit" || $sub == "label delete" ]]; then name=$1; shift; fi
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
    -n|--name) newname=$2; shift ;;
    -f|--force) force=1 ;;
    -R|--repo|-L|--limit|--comment|--search|-S|--workflow|--head|--base|-A|--author) shift ;;
  esac
  shift
done
labels_json() { if [ $# -gt 0 ]; then printf '%s\n' "$@" | jq -R . | jq -sc .; else echo '[]'; fi; }
check_labels() { local l; for l in "$@"; do label_exists "$l" || fail "could not add label: '$l' not found"; done; }
listing() { # listing <true for pull requests, false for issues>
  jq -c --arg s "$state" --argjson pr "$1" --argjson l "$(labels_json "${labels[@]}")" \
    "[.[] | select((.pr // false) == \$pr) | select(\$s == \"all\" or (.state | ascii_downcase) == \$s) |
      select(. as \$i | all(\$l[]; . as \$x | \$i.labels | index(\$x))) | $VIEW]" "$I" | pick "$jsonf" "$filter"
}
if [ -e "$S/refuse-bodies" ] && [[ $sub == "issue list" || $sub == "issue view" ]] && [[ ,$jsonf, == *,body,* ]]; then
  fail 'HTTP 403: Resource not accessible by integration (bodies refused by the test)'
fi

case $sub in
  "repo view") if [ -n "$filter" ]; then jq -rn "{nameWithOwner: \"owner/project\", name: \"project\", owner: {login: \"owner\"}} | $filter"
    else echo '{"nameWithOwner": "owner/project"}'; fi ;;
  "label list") jq -c 'map({name, color, description})' "$L" | pick "$jsonf" "${filter:-.[].name}" ;;
  "label create")
    if label_exists "$name"; then
      [ "$force" = 1 ] || fail "label with name \"$name\" already exists; use \`--force\` to update its color and description"
      jq --arg n "$name" --arg c "$color" --arg d "$desc" 'map(if .name == $n then .color = $c | .description = $d else . end)' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    else
      jq --arg n "$name" --arg c "$color" --arg d "$desc" '. + [{name: $n, color: $c, description: $d}]' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    fi
    changed ;;
  "label delete")
    jq --arg n "$name" 'map(select(.name != $n))' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    changed ;;
  "label edit")
    jq --arg n "$name" --arg nn "$newname" --arg c "$color" --arg d "$desc" 'map(if .name == $n then
      (if $nn != "" then .name = $nn else . end) | (if $c != "" then .color = $c else . end) |
      (if $d != "" then .description = $d else . end) else . end)' "$L" >"$L.tmp" && mv "$L.tmp" "$L"
    changed ;;
  "issue create")
    ! grep -qxF -- "$title" "$S/refuse-create" 2>/dev/null || fail 'gh: HTTP 502 (refused by the test)'
    check_labels "${labels[@]}"
    n=$(cat "$S/next" 2>/dev/null || echo 500); echo $((n + 1)) >"$S/next"
    put --argjson n "$n" --arg t "$title" --arg b "$body" --argjson l "$(labels_json "${labels[@]}")" \
      '. + [{number: $n, title: $t, body: $b, labels: $l, state: "OPEN", parent: null, pr: false, comments: []}]'
    changed
    echo "https://github.com/owner/project/issues/$n" ;;
  "issue edit"|"pr edit")
    exists "$num" || fail "could not resolve to an issue or pull request with the number of $num"
    refused "edit-$num" && fail 'HTTP 403: Resource not accessible by integration (refused by the test)'
    check_labels "${labels[@]}"
    before=$(snapshot "$num")
    put --argjson n "$num" --argjson a "$(labels_json "${labels[@]}")" --argjson r "$(labels_json "${removes[@]}")" \
      'map(if .number == $n then .labels = ((.labels + $a | unique) - $r) else . end)'
    [ -z "$title" ] || put --argjson n "$num" --arg t "$title" 'map(if .number == $n then .title = $t else . end)'
    [ "$has_body" = 0 ] || put --argjson n "$num" --arg b "$body" 'map(if .number == $n then .body = $b else . end)'
    [ "$before" = "$(snapshot "$num")" ] || changed ;;
  "issue view"|"pr view")
    exists "$num" || fail "could not resolve to an issue or pull request with the number of $num"
    jq -c --argjson n "$num" ".[] | select(.number == \$n) | $VIEW" "$I" | pick "$jsonf" "$filter" ;;
  "issue list") listing false ;;
  "pr list") [ ! -e "$S/refuse-pr-list" ] || fail "$(cat "$S/refuse-pr-list")"; listing true ;;
  "issue comment"|"pr comment")
    exists "$num" || fail "could not resolve to an issue with the number of $num"
    put --argjson n "$num" --arg b "$body" 'map(if .number == $n then .comments += [{body: $b}] else . end)'
    changed ;;
  "issue close"|"issue reopen"|"issue delete"|"issue transfer"|"pr close")
    put --argjson n "$num" 'map(if .number == $n then .state = "CLOSED" else . end)'
    changed ;;
  "run list") jq -c . "$S/runs.json" 2>/dev/null | pick "$jsonf" "$filter" ;;
  "run view") echo '{"jobs": []}' ;;
  "workflow run"|"run cancel"|"run rerun") changed ;;
  *) fail "gh $sub: not supported by the test's fake GitHub" ;;
esac
exit 0
EOF
# The ranking agent: a stub claude. It records each run (its arguments and its input) in agent-input-<n> and answers,
# for each number of agent-numbers ("11 17" by default), the priority of agent-priority (should by default) with the
# reason "touches the login path"; with agent-mode "fail" it fails.
cat >"$BIN/claude" <<EOF
#!/usr/bin/env bash
S=$GH
EOF
cat >>"$BIN/claude" <<'EOF'
n=$(( $(cat "$S/agent-count" 2>/dev/null || echo 0) + 1 )); echo "$n" >"$S/agent-count"
{ printf '%s\n' "$@"; [ -t 0 ] || cat; } >"$S/agent-input-$n"
[ "$(cat "$S/agent-mode" 2>/dev/null)" != fail ] || { echo 'the ranking agent crashed' >&2; exit 1; }
jq -cn --arg p "$(cat "$S/agent-priority" 2>/dev/null || echo should)" --arg nums "$(cat "$S/agent-numbers" 2>/dev/null || echo '11 17')" '
  {priorities: [$nums | split(" ")[] | select(length > 0) | {number: tonumber, priority: $p, reason: "touches the login path"}]} as $o |
  {type: "result", subtype: "success", is_error: false, result: ($o | tojson), structured_output: $o}'
EOF
chmod +x "$BIN"/*
PATH_WITH_STUBS="$BIN:$PATH"
# A PATH without any gh: the stub agent and every other command of PATH, linked into one folder.
NOGH=$TMP/nogh
mkdir -p "$NOGH"
IFS=: read -ra path_dirs <<<"$PATH_WITH_STUBS"
for d in "${path_dirs[@]}"; do
  for f in "$d"/*; do n=${f##*/}; [ "$n" = gh ] || [ ! -x "$f" ] || [ -e "$NOGH/$n" ] || ln -s "$f" "$NOGH/$n"; done
done

gh_reset() { # an empty fake GitHub
  rm -rf "$GH"; mkdir -p "$GH"
  echo '[]' >"$GH/issues.json"; echo '[]' >"$GH/labels.json"; echo '[]' >"$GH/runs.json"; : >"$GH/calls"; : >"$GH/changes"
}
labels_exist() { # labels_exist <name>...: the repository defines these labels, with the owner's colour
  local l
  for l in "$@"; do
    jq --arg n "$l" '. + [{name: $n, color: "000000", description: "the owner'"'"'s"}]' "$GH/labels.json" >"$GH/l.json" && mv "$GH/l.json" "$GH/labels.json"
  done
}
issue() { # issue <number> <OPEN|CLOSED> <parent or -> <labels, comma-separated> <title> [pr]
  local par=$3
  [ "$par" != - ] || par=null
  jq --argjson n "$1" --arg s "$2" --argjson p "$par" --arg l "$4" --arg t "$5" --argjson pr "${6:-false}" \
    '. + [{number: $n, title: $t, body: "The owner wrote this.", labels: ($l | split(",") | map(select(length > 0))), state: $s,
      parent: $p, pr: $pr, comments: []}]' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
}
F_LABELS=(ai-dev priority:high priority:low priority:must priority:should priority:could priority:wont type:request type:use-case
  type:technical type:ai-request base-bug bug enhancement factory-update factory:implement factory:test)
fixture_issues() { # the issues of fixture F
  issue 10 OPEN - type:request,priority:high 'Export invoices'
  issue 11 OPEN - type:request 'Login with SSO'
  issue 12 OPEN - type:request,priority:could,priority:low 'Dark mode'
  issue 15 OPEN - type:request,priority:must,priority:should,priority:low 'Audit log'
  issue 16 OPEN - type:request,priority:low 'Print labels'
  issue 17 OPEN - type:request,priority:high,priority:low 'Bulk import'
  issue 131 OPEN - type:ai-request 'Speed up the build'
  issue 132 OPEN - type:ai-request,priority:should,priority:high 'Retry flaky uploads'
  issue 18 CLOSED - type:request,priority:high 'Old request'
  issue 89 OPEN - type:request,priority:should 'Checkout'
  issue 81 OPEN 89 type:use-case,priority:high 'Pay by card'
  issue 80 OPEN 81 type:technical 'Card form validation'
  issue 67 CLOSED - bug 'Crash on empty cart'
  issue 76 OPEN 67 type:technical '[#67] Guard the empty cart'
  issue 133 OPEN - base-bug 'Tests fail on main'
  issue 30 OPEN - enhancement 'Loose idea'
  issue 200 OPEN - factory-update,type:technical 'Agent factory v1.1.1 is available'
  issue 42 OPEN 89 type:use-case,factory:implement,ai-dev 'Pay by bank transfer'
  issue 43 CLOSED - type:use-case,ai-dev 'Old work'
  issue 44 OPEN - ai-dev 'ai-dev #42: Pay by bank transfer' true
}
fixture_f() { gh_reset; labels_exist "${F_LABELS[@]}"; fixture_issues; }

# ---- the project and the releases ----
# source_copy <dir>: the factory as a release ships it (tracked and new files, no .git).
source_copy() {
  mkdir -p "$1"
  git -C "$ROOT" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do [ ! -f "$ROOT/$f" ] || printf '%s\0' "$f"; done |
    tar -C "$ROOT" --null -T - -cf - | tar -C "$1" -xf -
}
# release <folder> <version> [as-is]: the release v<version> of the factory of this repository, published in the
# folder as GitHub publishes it (tarball and SHA256SUMS). Without as-is, core/VERSION says <version>.
release() {
  local v=$2 src=$TMP/src-$2 dir=$1/releases/download/v$2
  source_copy "$src"
  [ "${3:-}" = as-is ] || echo "$v" >"$src/core/VERSION"
  mkdir -p "$dir"
  tar -czf "$dir/agent-factory-v$v.tar.gz" -C "$TMP" --transform "s|^src-$v|agent-factory-v$v|" "src-$v"
  (cd "$dir" && sha256sum "agent-factory-v$v.tar.gz" >SHA256SUMS)
}
REL=$TMP/rel
for v in 1.1.5 1.2.0 1.3.0 1.4.0; do release "$REL" "$v"; done

# The project: installed by the factory, a GitHub remote, the run state of #42 committed; then each case takes a copy
# and says which version is installed.
TPL=$TMP/template
mkdir -p "$TPL/docs/changes/2026-12-01-0900-issue-42-pay-by-bank-transfer"
(
  cd "$TPL" || exit 1
  G init -q -b main && printf '# Shop\n' >README.md
  printf '{"issue": 42, "stage": "implement", "round": 0}\n' >docs/changes/2026-12-01-0900-issue-42-pay-by-bank-transfer/state.json
  G add -A && G commit -q -m init
  git remote add origin https://github.com/owner/project.git
) || exit 1
gh_reset
(cd "$TPL" && PATH="$PATH_WITH_STUBS" "$ROOT/install.sh" --from "$ROOT" --target "$TPL" --with-github >"$TMP/template.log" 2>&1) ||
  { cat "$TMP/template.log"; exit 1; }
(cd "$TPL" && G add -A && G commit -q -m factory) || exit 1
project() { # project <installed version>: a new copy of the project; prints its folder
  local d
  d=$(mktemp -d "$TMP/project.XXXXXX")
  cp -r "$TPL/." "$d"
  sed -i "s/^# version .*/# version $1/" "$d/.factory/manifest.tsv"
  (cd "$d" && G commit -q --allow-empty -am "installed at $1") >/dev/null
  echo "$d"
}
# update <project> <tag> [args]: `factory update` from the release; output in $OUT, exit status in $RC.
# UPATH: the PATH it runs with (the stubs first by default); UREL: the folder of the releases.
update() {
  local d=$1 tag=$2
  shift 2
  RC=0
  OUT=$(cd "$d" && PATH="${UPATH:-$PATH_WITH_STUBS}" .factory/core/bin/factory update --repo "file://${UREL:-$REL}" --ref "$tag" "$@" </dev/null 2>&1) || RC=$?
}

# ---- reading the results ----
labels_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .labels | sort | join(",")' "$GH/issues.json"; }
parent_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .parent // "-"' "$GH/issues.json"; }
body_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .body' "$GH/issues.json"; }
comments_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .comments | length' "$GH/issues.json"; }
moscow_of() { labels_of "$1" | tr ',' '\n' | grep -E '^priority:(must|should|could|wont)$' | tr '\n' ',' | sed 's/,$//'; }
# The AI requests the update opened (the fake GitHub numbers new issues from 500).
new_ai() { jq -r '.[] | select(.number >= 500 and (.labels | index("type:ai-request"))) | .number' "$GH/issues.json"; }
new_ai_titles() { jq -r '[.[] | select(.number >= 500 and (.labels | index("type:ai-request"))) | .title] | sort | join(";")' "$GH/issues.json"; }
ai_titled() { jq -r --arg t "$1" '[.[] | select(.number >= 500 and (.labels | index("type:ai-request")) and .title == $t) | .number][0] // ""' "$GH/issues.json"; }
carrying() { jq -r --arg l "$1" '[.[] | select(.labels | index($l)) | .number] | join(" ")' "$GH/issues.json"; }
changes() { cat "$GH/changes"; }
agent_runs() { cat "$GH/agent-count" 2>/dev/null || echo 0; }
agent_input() { cat "$GH"/agent-input-* 2>/dev/null; }
# section <text>: the migration section of an update's output, from its heading up to the installer's done: line (or
# the end of the code block of a summary); each line without its list marker and backticks.
section() {
  awk '/^[[:space:]]*## Migration to request priorities[[:space:]]*$/ {on = 1} on && (/^done: / || /^```/) {exit} on' <<<"$1" |
    sed -E 's/^[[:space:]]*([-*][[:space:]]+)?//; s/`//g; s/[[:space:]]+$//'
}
# part <section> <title>: the non-empty lines of its "### <title>" list
part() { awk -v t="### $2" '$0 == t {on = 1; next} /^##/ {on = 0} on && NF' <<<"$1"; }

is() { [ "$2" = "$3" ] || printf '%s: %s, expected %s\n' "$1" "${2:-(nothing)}" "${3:-(nothing)}"; }
has() { grep -qiE -- "$3" <<<"$2" || printf '%s does not match /%s/:\n%s\n' "$1" "$3" "$2"; }
hasnt() { ! grep -qiE -- "$3" <<<"$2" || printf '%s matches /%s/:\n%s\n' "$1" "$3" "$2"; }
line() { grep -qxF -- "$2" <<<"$1" || printf 'no line "%s" in the migration section:\n%s\n' "$2" "$1"; }
line_re() { grep -qE -- "$2" <<<"$1" || printf 'no line matching /%s/ in the migration section:\n%s\n' "$2" "$1"; }
ran_ok() { [ "$RC" = 0 ] || printf 'factory update exited with %s:\n%s\n' "$RC" "$(tail -15 <<<"$OUT")"; }
no_changes() { [ ! -s "$GH/changes" ] || printf 'changes on GitHub:\n%s\n' "$(changes)"; }
no_agent() { [ "$(agent_runs)" = 0 ] || echo "the ranking agent ran $(agent_runs) time(s)"; }
installed_at() { grep -qx "# version $2" "$1/.factory/manifest.tsv" || echo "the project is at $(sed -n 's/^# version //p' "$1/.factory/manifest.tsv"), expected $2"; }
no_section() { ! grep -qF 'Migration to request priorities' <<<"$OUT" || printf 'the output has a migration section:\n%s\n' "$(section "$OUT")"; }

# ==== the update from 1.1.0 to the migration release, on fixture F ====
echo "the update from 1.1.0 to 1.2.0"
fixture_f
PF=$(project 1.1.0)
update "$PF" v1.2.0 --summary "$TMP/summary-f.md"
S1=$(section "$OUT")
AI76=$(ai_titled '[#67] Guard the empty cart')
AI133=$(ai_titled 'Tests fail on main')
AGENT_INPUT=$(agent_input)
AGENT_RUNS1=$(agent_runs)
cp "$GH/issues.json" "$TMP/issues-after-first.json"

p=""
add ran_ok
add is "labels of #10" "$(labels_of 10)" "priority:must,type:request"
add is "labels of #16" "$(labels_of 16)" "priority:could,type:request"
add is "labels of #12" "$(labels_of 12)" "priority:could,type:request"
expect "TC-001 priority:high becomes priority:must, priority:low becomes priority:could, a MoSCoW label stays and loses priority:low" "$p"
p=""
add line "$S1" '#10 must: was priority:high'
add line "$S1" '#16 could: was priority:low'
add line "$S1" '#12 could: kept, already labelled'
expect "TC-001 the notice lists #10 must: was priority:high, #16 could: was priority:low, #12 could: kept, already labelled" "$p"

p=""
add is "labels of #15" "$(labels_of 15)" "priority:must,priority:should,type:request"
add line "$S1" '#15 conflicting priority labels: label it with one priority'
expect "TC-002 #15 keeps its two MoSCoW labels, loses priority:low, and is listed as conflicting" "$p"

p=""
add is "labels of #11" "$(labels_of 11)" "priority:should,type:request"
add is "labels of #17" "$(labels_of 17)" "priority:should,type:request"
expect "TC-003 #11 (no priority label) and #17 (both old labels) get the ranking agent's priority:should and lose the old labels" "$p"
p=""
add line_re "$S1" '^#11 should: touches the login path.*ranking agent'
add line_re "$S1" '^#17 should: touches the login path.*ranking agent'
expect "TC-003 the notice lists #11 and #17 should with the agent's reason, marked as proposed by the ranking agent" "$p"
p=""
add has "the ranking agent's input" "$AGENT_INPUT" 'Login with SSO'
add has "the ranking agent's input" "$AGENT_INPUT" 'Bulk import'
add hasnt "the ranking agent's input" "$AGENT_INPUT" 'Export invoices|Dark mode|Audit log|Print labels|Checkout'
expect "TC-003 the ranking agent is asked about #11 and #17, and not about #10, #12, #15, #16 or #89" "$p"

p=""
add is "labels of AI request #131" "$(labels_of 131)" "type:ai-request"
add is "labels of AI request #132" "$(labels_of 132)" "priority:high,priority:should,type:ai-request"
add is "labels of closed request #18" "$(labels_of 18)" "priority:high,type:request"
add is "labels of use case #81" "$(labels_of 81)" "priority:high,type:use-case"
expect "TC-005 AI requests, closed requests and use cases keep their priority labels as they were" "$p"
p=""
add hasnt "the request priorities list" "$(part "$S1" 'Request priorities')" '^#(131|132|18|81)([^0-9]|$)'
expect "TC-005 #131, #132, #18 and #81 are not in the notice's request priorities list" "$p"

p=""
add is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" ""
add is "labels of #42" "$(labels_of 42)" "factory:implement,type:use-case"
add is "comments on #42" "$(comments_of 42)" 0
add is "the run state of #42" "$(cat "$PF/docs/changes/2026-12-01-0900-issue-42-pay-by-bank-transfer/state.json")" '{"issue": 42, "stage": "implement", "round": 0}'
expect "TC-006 ai-dev is removed from #42, #43 and pull request #44; #42 keeps factory:implement, gets no comment, its run state is unchanged" "$p"
p=""
add line "$(part "$S1" 'The ai-dev label')" 'ai-dev was removed from 3 issues and pull requests.'
add is "labels the repository defines" "$(jq -r '[.[].name | select(. == "ai-dev" or . == "priority:high" or . == "priority:low")] | sort | join(",")' "$GH/labels.json")" "ai-dev,priority:high,priority:low"
expect "TC-006 the notice says ai-dev was removed from 3 issues and pull requests; the labels ai-dev, priority:high and priority:low still exist" "$p"

p=""
[ -n "$AI76" ] || p+="no AI request titled as #76"$'\n'
if [ -n "$AI76" ]; then
  add is "labels of the AI request of #76" "$(labels_of "$AI76")" "priority:could,type:ai-request"
  add is "parent of #76" "$(parent_of 76)" "$AI76"
  add has "labels of #76" "$(labels_of 76)" 'type:technical'
fi
expect "TC-009 a new AI request type:ai-request and priority:could, titled as #76, holds #76, which keeps type:technical" "$p"
p=""
if [ -n "$AI76" ]; then
  B=$(body_of "$AI76")
  add has "the body of the AI request of #76" "$B" '#76([^0-9]|$)'
  add has "the body of the AI request of #76" "$B" '#67([^0-9]|$)'
  add has "the body of the AI request of #76" "$B" 'migrat'
  add has "the body of the AI request of #76" "$B" 'request priorit'
  add has "the body of the AI request of #76" "$B" 'priority:could'
  add has "the body of the AI request of #76" "$B" 'owner (may|can) change'
  add line "$S1" "ai-request #$AI76 (could) holds #76"
else p="no AI request titled as #76"; fi
expect "TC-009 its body names #76 and #67, the migration to request priorities, could and the owner's change; the notice lists it" "$p"

p=""
[ -n "$AI133" ] || p+="no AI request titled as #133"$'\n'
if [ -n "$AI133" ]; then
  add is "labels of the AI request of #133" "$(labels_of "$AI133")" "priority:must,type:ai-request"
  add is "parent of #133" "$(parent_of 133)" "$AI133"
  add is "labels of #133" "$(labels_of 133)" "base-bug,type:technical"
  B=$(body_of "$AI133")
  add has "the body of the AI request of #133" "$B" 'base[ -]bug'
  add has "the body of the AI request of #133" "$B" 'priority:must'
  add is "issues the body of the AI request of #133 names" "$(grep -oE '#[0-9]+' <<<"$B" | sort -u | grep -vxE "#(133|$AI133)" | tr '\n' ' ')" ""
fi
expect "TC-010 a new AI request priority:must holds base bug #133, now type:technical; its body says base bug, must, and names no former parent" "$p"

p=""
add is "parent of #80" "$(parent_of 80)" 81
add is "titles of the AI requests opened" "$(new_ai_titles)" "Tests fail on main;[#67] Guard the empty cart"
for n in $(new_ai); do add hasnt "the body of AI request #$n" "$(body_of "$n")" '#80([^0-9]|$)'; done
expect "TC-011 #80 of a use case of open request #89 is unchanged; exactly two AI requests are opened, for #76 and #133, none for #200, #30, #42 or #44" "$p"

p=""
add is "labels of #30" "$(labels_of 30)" "enhancement"
add is "comments on #30" "$(comments_of 30)" 0
add is "parent of #30" "$(parent_of 30)" "-"
add is "an AI request titled as #30" "$(ai_titled 'Loose idea')" ""
expect "TC-014 loose issue #30 keeps its labels, gets no comment, no parent and no AI request" "$p"
LOOSE=$(part "$S1" 'Loose issues')
p=""
add line "$LOOSE" '#30 Loose idea'
add has "the loose issues list" "$LOOSE" 'turn .*into a request'
add hasnt "the loose issues list" "$LOOSE" '^#67([^0-9]|$)'
expect "TC-014 the notice lists #30 Loose idea with a sentence asking to turn each into a request, and not closed #67" "$p"

SUM1=$(section "$(cat "$TMP/summary-f.md" 2>/dev/null)")
p=""
[ -n "$S1" ] || p+="the printed output has no migration section"$'\n'
add is "the migration section of the summary file" "$SUM1" "$S1"
expect "TC-015 the --summary file has the same migration section as the printed output" "$p"
REVIEW=$(part "$S1" 'What to review')
p=""
add has "what to review" "$REVIEW" 'ranking agent'
add has "what to review" "$REVIEW" 'ai[ -]requests?'
add has "what to review" "$REVIEW" 'loose'
add is "the last part of the section" "$(grep -E '^### ' <<<"$S1" | tail -1)" '### What to review'
expect "TC-015 the section ends with what to review: the ranking agent's priorities, the AI requests opened and the loose issues" "$p"

# ==== the same update run again ====
echo "the same update run a second time"
(cd "$PF" && git reset -q --hard && git clean -fdq) # the refreshed update pull request starts again from 1.1.0
: >"$GH/changes"
update "$PF" v1.2.0
S2=$(section "$OUT")
p=""
add ran_ok
add no_changes
add is "runs of the ranking agent" "$(agent_runs)" "$AGENT_RUNS1"
add is "AI requests opened in all" "$(new_ai | wc -l | tr -d ' ')" 2
expect "TC-017 a second run changes nothing on GitHub, opens no AI request and does not run the ranking agent" "$p"
p=""
add line_re "$S2" '^#10 must: kept'
add line_re "$S2" '^#11 should: kept'
add line "$S2" "ai-request #${AI76:-?} (could) already holds #76"
add line "$S2" "ai-request #${AI133:-?} (must) already holds #133"
expect "TC-017 the second notice lists #10 must and #11 should as kept, and the AI requests of the first run as already holding their work" "$p"
p=""
add is "open AI requests titled as #76" "$(jq '[.[] | select(.state == "OPEN" and (.labels | index("type:ai-request")) and .title == "[#67] Guard the empty cart")] | length' "$GH/issues.json")" 1
add line "$S2" "ai-request #${AI76:-?} (could) already holds #76"
expect "TC-108 when the first run's body edit and link succeeded, a rerun opens no AI request for #76 and lists it as already held" "$p"

p=""
add is "labels of AI request #131" "$(labels_of 131)" "type:ai-request"
add is "labels of AI request #132" "$(labels_of 132)" "priority:high,priority:should,type:ai-request"
for n in ${AI76:-} ${AI133:-}; do
  add is "priority labels of AI request #$n" "$(labels_of "$n" | tr ',' '\n' | grep -c '^priority:')" 1
  add is "labels of AI request #$n after the second run" "$(labels_of "$n")" "$(jq -r --argjson n "$n" '.[] | select(.number == $n) | .labels | sort | join(",")' "$TMP/issues-after-first.json")"
done
[ -n "${AI76:-}" ] && [ -n "${AI133:-}" ] || p+="the first run opened no AI request for #76 or #133"$'\n'
expect "TC-027 AI requests that existed keep their priority labels; those the update opened have one each, unchanged by the second run" "$p"

# ==== the ranking agent's answer ====
echo "the ranking agent's answer"
for word in wont urgent; do
  fixture_f
  echo "$word" >"$GH/agent-priority"
  update "$(project 1.1.0)" v1.2.0
  S=$(section "$OUT")
  p=""
  add ran_ok
  add is "MoSCoW labels of #11" "$(moscow_of 11)" ""
  add line_re "$S" '^#11 no priority: .+'
  expect "TC-004 an agent proposal of $word is rejected: #11 gets no MoSCoW label and is listed no priority with a reason" "$p"
done

# ==== issues in the factory ====
echo "issues in the factory"
fixture_f
issue 45 OPEN 89 type:use-case,factory:test,ai-dev 'Refund'
echo '[{"databaseId": 1, "status": "queued", "displayTitle": "factory #42", "workflowName": "factory"},
  {"databaseId": 2, "status": "in_progress", "displayTitle": "factory #45", "workflowName": "factory"}]' >"$GH/runs.json"
update "$(project 1.1.0)" v1.2.0
stage_labels() { labels_of "$1" | tr ',' '\n' | grep '^factory:' | tr '\n' ' '; }
p=""
add ran_ok
add is "workflow runs dispatched, cancelled or rerun" "$(grep -E '^(workflow run|run (cancel|rerun))' "$GH/calls")" ""
add is "stage label of #42" "$(stage_labels 42)" "factory:implement "
add is "stage label of #45" "$(stage_labels 45)" "factory:test "
add is "comments on #42 and #45" "$(comments_of 42) $(comments_of 45)" "0 0"
expect "TC-008 the queued run of #42 and the running run of #45 are not launched, stopped or restarted, and keep their stage labels" "$p"

echo "no ai-dev anywhere"
fixture_f
jq 'map(.labels -= ["ai-dev"])' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
update "$(project 1.1.0)" v1.2.0
p=""
add ran_ok
add line "$(part "$(section "$OUT")" 'The ai-dev label')" 'No issue or pull request carried ai-dev.'
expect "TC-007 when no issue or pull request carries ai-dev, the notice says that no issue or pull request carried it" "$p"

echo "work under a closed parent of an open request"
gh_reset
labels_exist "${F_LABELS[@]}"
issue 89 OPEN - type:request,priority:should 'Checkout'
issue 95 CLOSED 89 type:use-case 'Pay by card'
issue 90 OPEN 95 type:technical 'Card form validation'
update "$(project 1.1.0)" v1.2.0
p=""
add ran_ok
add is "parent of #90" "$(parent_of 90)" 95
add is "AI requests opened" "$(new_ai)" ""
expect "TC-012 #90, whose closed parent belongs to open request #89, gets no AI request" "$p"

echo "labels missing from the repository"
gh_reset
labels_exist ai-dev priority:high priority:low type:request type:use-case type:technical base-bug bug enhancement factory-update factory:implement
jq '. + [{name: "priority:should", color: "123456", description: "Ours"}]' "$GH/labels.json" >"$GH/l.json" && mv "$GH/l.json" "$GH/labels.json"
fixture_issues
update "$(project 1.1.0)" v1.2.0
p=""
add ran_ok
for l in type:ai-request priority:must priority:should priority:could priority:wont; do
  add is "definitions of $l" "$(jq --arg n "$l" '[.[] | select(.name == $n)] | length' "$GH/labels.json")" 1
done
add is "priority:should" "$(jq -c '.[] | select(.name == "priority:should") | [.color, .description]' "$GH/labels.json")" '["123456","Ours"]'
expect "TC-013 the missing labels are created once each and priority:should keeps its colour and description" "$p"

echo "nothing to migrate"
gh_reset
labels_exist "${F_LABELS[@]}"
update "$(project 1.1.0)" v1.2.0
S=$(section "$OUT")
p=""
add ran_ok
add is "the request priorities list" "$(part "$S" 'Request priorities')" none
add is "the AI requests opened list" "$(part "$S" 'AI requests opened')" none
add is "the loose issues list" "$(part "$S" 'Loose issues')" none
add line "$(part "$S" 'The ai-dev label')" 'No issue or pull request carried ai-dev.'
expect "TC-016 with nothing to migrate, each list reads none and the ai-dev entry says no issue or pull request carried it" "$p"

# ==== when the migration runs ====
echo "updates that do not cross the migration release"
fixture_f
update "$(project 1.2.0)" v1.3.0
p=""
add ran_ok
add no_changes
add no_agent
add no_section
expect "TC-018 an update from 1.2.0 to 1.3.0 changes nothing on GitHub, runs no agent and has no migration section" "$p"
fixture_f
update "$(project 1.3.0)" v1.4.0
p=""
add ran_ok
add no_changes
add no_agent
add no_section
expect "TC-018 an update from 1.3.0 to 1.4.0 changes nothing on GitHub, runs no agent and has no migration section" "$p"
fixture_f
update "$(project 1.1.0)" v1.1.5
p=""
add ran_ok
add no_changes
add no_agent
add no_section
expect "TC-019 an update from 1.1.0 to 1.1.5, older than the migration release, changes nothing on GitHub and has no migration section" "$p"

echo "--dry-run"
fixture_f
PD=$(project 1.1.0)
update "$PD" v1.2.0 --dry-run
S=$(section "$OUT")
p=""
add ran_ok
add no_changes
add no_agent
add is "files changed in the project" "$(git -C "$PD" status --porcelain)" ""
expect "TC-020 factory update --dry-run changes nothing on GitHub, runs no agent and leaves the installed files as they were" "$p"
p=""
add line "$S" '#10 must: was priority:high'
add line "$S" '#11 priority to be proposed by the ranking agent'
add line "$S" 'ai-request (could) for #76'
add line "$S" 'ai-request (must) for #133'
add line "$S" '#30 Loose idea'
add line "$(part "$S" 'The ai-dev label')" 'ai-dev would be removed from 3 issues and pull requests.'
expect "TC-020 the dry run lists #10 must, #11 to be proposed by the agent, the AI requests for #76 and #133 unnumbered, #30 and the ai-dev count" "$p"

# ==== failures ====
echo "GitHub cannot be read"
did_not_run() { # did_not_run <project>: the files are updated, nothing changed on GitHub, the section says why and where to look
  local s
  s=$(section "$OUT")
  ran_ok
  installed_at "$1" 1.2.0
  no_changes
  grep -qE 'did not run: .+' <<<"$s" || printf 'the section does not say the migration did not run, and why:\n%s\n' "$s"
  grep -qF 'core/docs/UPDATING.md' <<<"$s" || printf 'the section does not point to core/docs/UPDATING.md:\n%s\n' "$s"
}
fixture_f
PX=$(project 1.1.0)
UPATH=$NOGH update "$PX" v1.2.0
p=$(did_not_run "$PX")
expect "TC-021 without gh, the files are updated, exit 0, nothing changes and the section says the migration did not run, why, and UPDATING.md" "$p"
fixture_f
touch "$GH/unauth"
PX=$(project 1.1.0)
update "$PX" v1.2.0
p=$(did_not_run "$PX")
expect "TC-021 with gh not authenticated, the files are updated, exit 0, nothing changes and the section says why" "$p"
fixture_f
PX=$(project 1.1.0)
git -C "$PX" remote remove origin
update "$PX" v1.2.0
p=$(did_not_run "$PX")
expect "TC-021 in a project without a GitHub remote, the files are updated, exit 0, nothing changes and the section says why" "$p"
fixture_f
touch "$GH/down"
PX=$(project 1.1.0)
update "$PX" v1.2.0
p=$(did_not_run "$PX")
expect "TC-021 when every read of GitHub fails, the files are updated, exit 0, nothing changes and the section says why" "$p"

echo "the ranking agent fails"
agent_failed() {
  local s
  s=$(section "$OUT")
  ran_ok
  is "MoSCoW labels of #11 and #17" "$(moscow_of 11) $(moscow_of 17)" " "
  line "$s" '#11 no priority: the ranking agent failed; label it by hand'
  line "$s" '#17 no priority: the ranking agent failed; label it by hand'
  is "labels of #10" "$(labels_of 10)" "priority:must,type:request"
  is "titles of the AI requests opened" "$(new_ai_titles)" "Tests fail on main;[#67] Guard the empty cart"
  is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" ""
}
fixture_f
echo fail >"$GH/agent-mode"
update "$(project 1.1.0)" v1.2.0
p=$(agent_failed)
expect "TC-022 when the agent exits non-zero, #11 and #17 stay without priority, listed as failed, and the rest of the migration is done" "$p"
fixture_f
FACTORY_PRIORITY_AGENT=$TMP/no-such-agent update "$(project 1.1.0)" v1.2.0
p=$(agent_failed)
expect "TC-022 when the agent cannot start, #11 and #17 stay without priority, listed as failed, and the rest of the migration is done" "$p"

echo "a change refused by GitHub"
fixture_f
touch "$GH/refuse-edit-10"
update "$(project 1.1.0)" v1.2.0
S=$(section "$OUT")
p=""
add ran_ok
add line_re "$S" '^#10([^0-9].*)?failed'
add is "labels of #12 and #16" "$(labels_of 12) $(labels_of 16)" "priority:could,type:request priority:could,type:request"
add is "titles of the AI requests opened" "$(new_ai_titles)" "Tests fail on main;[#67] Guard the empty cart"
expect "TC-023 a refused label change on #10 is listed as failed, #12 and #16 are migrated, the AI requests opened, exit 0" "$p"
fixture_f
touch "$GH/refuse-edit-42"
echo 'Tests fail on main' >"$GH/refuse-create"
update "$(project 1.1.0)" v1.2.0
S=$(section "$OUT")
p=""
add ran_ok
add line_re "$S" '#42([^0-9].*)?failed'
add line_re "$S" '#133([^0-9].*)?failed'
add is "titles of the AI requests opened" "$(new_ai_titles)" "[#67] Guard the empty cart"
add is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" "42"
expect "TC-023 a refused ai-dev removal on #42 and a refused AI request for #133 are listed as failed, #76 still gets its AI request, exit 0" "$p"

fixture_f
touch "$GH/refuse-link-76"
update "$(project 1.1.0)" v1.2.0 --summary "$TMP/summary-link.md"
S=$(section "$OUT")
A=$(ai_titled '[#67] Guard the empty cart')
p=""
add ran_ok
[ -n "$A" ] || p+="no AI request titled as #76"$'\n'
[ -z "$A" ] || add has "the body of the AI request of #76" "$(body_of "$A")" '#76([^0-9]|$)'
add line_re "$S" 'link.*#76.*failed|#76.*link.*failed'
add has "the summary file" "$(cat "$TMP/summary-link.md" 2>/dev/null)" 'Updates the agent factory'
expect "TC-024 a refused sub-issue link of #76 is listed as failed, its AI request names #76, and the update writes its summary, exit 0" "$p"

fixture_f
TAMPERED=$TMP/rel-tampered
mkdir -p "$TAMPERED/releases/download/v1.2.0"
cp "$REL/releases/download/v1.2.0/agent-factory-v1.2.0.tar.gz" "$TAMPERED/releases/download/v1.2.0/"
echo tampered >>"$TAMPERED/releases/download/v1.2.0/agent-factory-v1.2.0.tar.gz"
cp "$REL/releases/download/v1.2.0/SHA256SUMS" "$TAMPERED/releases/download/v1.2.0/"
UREL=$TAMPERED update "$(project 1.1.0)" v1.2.0
p=""
[ "$RC" != 0 ] || p+="factory update exited 0 on a checksum mismatch"$'\n'
add no_changes
add no_agent
expect "TC-025 an update that fails on a checksum mismatch exits non-zero and changes nothing on GitHub" "$p"

# ==== the whole flow, with the release of this repository ====
echo "the release of this repository"
RV=$(cat core/VERSION)
release "$TMP/rel-repo" "$RV" as-is
fixture_f
PE=$(project 1.1.0)
UREL=$TMP/rel-repo update "$PE" "v$RV" --summary "$PE.summary.md"
p=""
add ran_ok
add installed_at "$PE" "$RV"
add is "labels of #10" "$(labels_of 10)" "priority:must,type:request"
add is "labels of #11" "$(labels_of 11)" "priority:should,type:request"
add is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" ""
add is "titles of the AI requests opened" "$(new_ai_titles)" "Tests fail on main;[#67] Guard the empty cart"
expect "TC-028 factory update to the release of this repository ($RV) migrates the project: priorities, ai-dev, AI requests" "$p"
notes_at=$(grep -n '^#### Upgrade notes' "$PE.summary.md" 2>/dev/null | head -1 | cut -d: -f1)
section_at=$(grep -n '## Migration to request priorities' "$PE.summary.md" 2>/dev/null | head -1 | cut -d: -f1)
p=""
[ -n "$notes_at" ] || p+="the summary has no upgrade notes of the release"$'\n'
[ -n "$section_at" ] || p+="the summary has no migration section"$'\n'
[ -z "$notes_at" ] || [ -z "$section_at" ] || [ "$section_at" -gt "$notes_at" ] || p+="the migration section comes before the upgrade notes"$'\n'
expect "TC-028 the summary of the update holds the migration section after the release's upgrade notes" "$p"

# ==== #158: an earlier AI request is recognised without its later edits ====
echo "an earlier AI request whose later edits failed (#158)"
# The fake GitHub numbers the AI requests from 500: refusing edits from 500 refuses every edit of an AI request opened.
refuse_ai_edits() { local n; for n in $(seq 500 519); do touch "$GH/refuse-edit-$n"; done; }
refuse_links() { local n; for n in "$@"; do touch "$GH/refuse-link-$n"; done; }
accept_all() { rm -f "$GH"/refuse-edit-* "$GH"/refuse-link-*; }
# rerun <project> <tag> [args]: the update again, as the refreshed update pull request runs it (from 1.1.0)
rerun() {
  (cd "$1" && git reset -q --hard && git clean -fdq)
  : >"$GH/changes"
  update "$@"
}
open_ai_count() { jq '[.[] | select(.state == "OPEN" and (.labels | index("type:ai-request")))] | length' "$GH/issues.json"; }
open_ai_titled_count() { jq --arg t "$1" '[.[] | select(.state == "OPEN" and (.labels | index("type:ai-request")) and .title == $t)] | length' "$GH/issues.json"; }
open_ai_titled() { jq -r --arg t "$1" '[.[] | select(.state == "OPEN" and (.labels | index("type:ai-request")) and .title == $t) | .number][0] // ""' "$GH/issues.json"; }
numbers_named() { grep -oE '#[0-9]+' <<<"$(body_of "$1")" | sort -u | grep -vxF "#$1" | tr '\n' ' '; }
snapshot_all() { jq -S -c 'map({number, labels: (.labels | sort), parent, body, state}) | sort_by(.number)' "$GH/issues.json"; }
# fixture_g [tag]: fixture F and a first update to 1.2.0 (or tag) in project PG, with the body edit and the sub-issue
# link of every AI request it opens refused; then GitHub accepts everything again. G76 and G133: the AI requests of
# #76 and #133; GS1: the first run's section; G_PROBLEMS: what differs from that state.
fixture_g() {
  fixture_f
  refuse_ai_edits
  refuse_links 7 76 133 760
  PG=$(project 1.1.0)
  update "$PG" "${1:-v1.2.0}"
  GS1=$(section "$OUT")
  G76=$(ai_titled '[#67] Guard the empty cart')
  G133=$(ai_titled 'Tests fail on main')
  accept_all
  G_PROBLEMS=""
  [ -n "$G76" ] && [ -n "$G133" ] || G_PROBLEMS+="the first run opened no AI request for #76 or #133"$'\n'
  ! grep -qE '^Work: #' <<<"$(body_of "${G76:-0}")$(body_of "${G133:-0}")" || G_PROBLEMS+="the first run named the work in a body"$'\n'
  [ "$(parent_of 76) $(parent_of 133)" = "67 -" ] || G_PROBLEMS+="the first run linked #76 or #133: $(parent_of 76) $(parent_of 133)"$'\n'
  grep -qxF "ai-request #$G76 (could) opened for #76; link of #76 failed: gh: Resource not accessible by integration (HTTP 403)" <<<"$GS1" ||
    G_PROBLEMS+="the first run did not print the AI request of #76 as opened (could):"$'\n'"$GS1"$'\n'
}

fixture_g
B76=$(body_of "${G76:-0}") B133=$(body_of "${G133:-0}")
rerun "$PG" v1.2.0 --summary "$TMP/summary-g.md"
S=$(section "$OUT")
p="$G_PROBLEMS"
add ran_ok
add no_changes
add is "open AI requests" "$(open_ai_count)" 4
add is "the body of the AI request of #76" "$(body_of "${G76:-0}")" "$B76"
add is "the body of the AI request of #133" "$(body_of "${G133:-0}")" "$B133"
add is "parents of #76 and #133" "$(parent_of 76) $(parent_of 133)" "67 -"
add is "labels of #76 and #133" "$(labels_of 76) $(labels_of 133)" "type:technical base-bug,type:technical"
expect "TC-101 a rerun after both later edits failed opens no AI request and changes neither the AI requests nor #76 and #133" "$p"
p="$G_PROBLEMS"
add line "$S" "ai-request #${G76:-?} (could) already holds #76"
add line "$S" "ai-request #${G133:-?} (must) already holds #133"
expect "TC-101 the rerun's notice lists the first run's AI requests as already holding #76 (could) and #133 (must)" "$p"
SUMG=$(section "$(cat "$TMP/summary-g.md" 2>/dev/null)")
p="$G_PROBLEMS"
add line "$(part "$SUMG" 'AI requests opened')" "ai-request #${G76:-?} (could) already holds #76"
add is "the already holds #76 lines of the summary file" "$(grep -F 'already holds #76' <<<"$SUMG")" "$(grep -F 'already holds #76' <<<"$S")"
expect "TC-102 the --summary file's migration section has the same already holds #76 line as the printed output" "$p"

fixture_g
issue 7 OPEN - type:technical 'Tidy the logs'
issue 760 OPEN - type:technical 'Cache the catalogue'
rerun "$PG" v1.2.0
S=$(section "$OUT")
A7=$(open_ai_titled 'Tidy the logs') A760=$(open_ai_titled 'Cache the catalogue')
p="$G_PROBLEMS"
add ran_ok
add is "open AI requests titled as #7" "$(open_ai_titled_count 'Tidy the logs')" 1
add is "open AI requests titled as #760" "$(open_ai_titled_count 'Cache the catalogue')" 1
add is "open AI requests titled as #76" "$(open_ai_titled_count '[#67] Guard the empty cart')" 1
expect "TC-103 #7 and #760 each get exactly one AI request, not held by the AI request of #76, and #76 gets none" "$p"
p="$G_PROBLEMS"
add is "issues the body of the AI request of #7 names" "$(numbers_named "${A7:-0}")" "#7 "
add is "issues the body of the AI request of #760 names" "$(numbers_named "${A760:-0}")" "#760 "
expect "TC-103 the body of each new AI request names only its own work, #7 or #760" "$p"
p="$G_PROBLEMS"
add line "$S" "ai-request #${A7:-?} (could) holds #7"
add line "$S" "ai-request #${A760:-?} (could) holds #760"
add line "$S" "ai-request #${G76:-?} (could) already holds #76"
expect "TC-103 the notice lists the AI requests of #7 and #760 as opened and that of #76 as already holding it" "$p"

fixture_f
jq 'map(select(.number != 76))' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
issue 760 OPEN - type:technical 'Cache the catalogue'
refuse_ai_edits
refuse_links 133 760
PV=$(project 1.1.0)
update "$PV" v1.2.0
A760=$(ai_titled 'Cache the catalogue')
accept_all
issue 76 OPEN 67 type:technical '[#67] Guard the empty cart'
rerun "$PV" v1.2.0
S=$(section "$OUT")
A76=$(open_ai_titled '[#67] Guard the empty cart')
p=""
[ -n "$A760" ] || p+="the first run opened no AI request for #760"$'\n'
add ran_ok
add is "open AI requests titled as #760" "$(open_ai_titled_count 'Cache the catalogue')" 1
add is "open AI requests titled as #76" "$(open_ai_titled_count '[#67] Guard the empty cart')" 1
add line "$S" "ai-request #${A76:-?} (could) holds #76"
add line "$S" "ai-request #${A760:-?} (could) already holds #760"
expect "TC-103 an AI request opened first for #760 is not taken for that of #76: #76 gets its own, #760 none" "$p"

for refused in link edit; do
  fixture_f
  if [ "$refused" = link ]; then refuse_links 76 133; else refuse_ai_edits; fi
  PW=$(project 1.1.0)
  update "$PW" v1.2.0
  A=$(ai_titled '[#67] Guard the empty cart')
  accept_all
  p=""
  [ -n "$A" ] || p+="the first run opened no AI request for #76"$'\n'
  if [ "$refused" = link ]; then
    grep -qxF 'Work: #76' <<<"$(body_of "${A:-0}")" || p+="the first run did not name #76 in the body of its AI request"$'\n'
    [ "$(parent_of 76)" = 67 ] || p+="the first run linked #76"$'\n'
  else
    ! grep -qxF 'Work: #76' <<<"$(body_of "${A:-0}")" || p+="the first run named #76 in the body of its AI request"$'\n'
    [ "$(parent_of 76)" = "${A:-?}" ] || p+="the first run did not link #76"$'\n'
  fi
  rerun "$PW" v1.2.0
  S=$(section "$OUT")
  add ran_ok
  add is "open AI requests titled as #76" "$(open_ai_titled_count '[#67] Guard the empty cart')" 1
  add line "$S" "ai-request #${A:-?} (could) already holds #76"
  if [ "$refused" = link ]; then what="only the body edit succeeded"; else what="only the sub-issue link succeeded"; fi
  expect "TC-104 when $what, a rerun opens no AI request for #76 and lists it as already held" "$p"
done

fixture_g
jq --argjson n "${G76:-0}" 'map(if .number == $n then .state = "CLOSED" else . end)' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
rerun "$PG" v1.2.0
S=$(section "$OUT")
A=$(open_ai_titled '[#67] Guard the empty cart')
p="$G_PROBLEMS"
add ran_ok
add is "open AI requests titled as #76" "$(open_ai_titled_count '[#67] Guard the empty cart')" 1
[ "${A:-x}" != "${G76:-y}" ] || p+="the open AI request of #76 is the closed one, #$A"$'\n'
add line "$S" "ai-request #${A:-?} (could) holds #76"
add hasnt "the migration section" "$S" 'already holds #76$'
expect "TC-105 when the first run's AI request of #76 is closed, a rerun opens a new one for #76, listed as opened" "$p"

fixture_g
rerun "$PG" v1.2.0
SNAP2=$(snapshot_all)
rerun "$PG" v1.2.0
p="$G_PROBLEMS"
add ran_ok
add is "issues after the third run" "$(snapshot_all)" "$SNAP2"
add is "open AI requests after the third run" "$(open_ai_count)" 4
expect "TC-106 a second and a third run leave every issue's labels, parent and body and the AI requests as the first run left them" "$p"

fixture_f
issue 300 OPEN - type:ai-request,priority:could 'Handle the empty cart'
jq 'map(if .number == 300 then .body = "Please do the work for #76 when you can." else . end)' "$GH/issues.json" >"$GH/i.json" &&
  mv "$GH/i.json" "$GH/issues.json"
update "$(project 1.1.0)" v1.2.0
S=$(section "$OUT")
A=$(open_ai_titled '[#67] Guard the empty cart')
p=""
add ran_ok
[ -n "$A" ] || p+="no AI request opened for #76"$'\n'
add is "parent of #76" "$(parent_of 76)" "${A:-?}"
add line "$S" "ai-request #${A:-?} (could) holds #76"
add hasnt "the migration section" "$S" '^ai-request #300 '
expect "TC-107 an owner's AI request that mentions for #76 in prose does not hold #76: the migration opens its own" "$p"

fixture_g
touch "$GH/refuse-bodies"
rerun "$PG" v1.2.0
p="$G_PROBLEMS"
add ran_ok
add installed_at "$PG" 1.2.0
add is "open AI requests" "$(open_ai_count)" 4
expect "TC-109 when the bodies of AI requests cannot be read, the update exits 0, the files are updated and no AI request is opened" "$p"

UREL=$TMP/rel-repo fixture_g "v$RV"
UREL=$TMP/rel-repo rerun "$PG" "v$RV"
S=$(section "$OUT")
p="$G_PROBLEMS"
add ran_ok
add installed_at "$PG" "$RV"
add is "open AI requests whose body names #76" "$(jq '[.[] | select(.state == "OPEN" and (.labels | index("type:ai-request")) and (.body | test("#76([^0-9]|$)")))] | length' "$GH/issues.json")" 1
add line "$S" "ai-request #${G76:-?} (could) already holds #76"
expect "TC-110 factory update to the release of this repository, twice, the first with edits and links refused: #76 has one AI request" "$p"
# ==== #157: the update workflow has no ranking agent, and the documentation says so ====
# The catalogue of #157 numbers its cases from TC-001, already used above: the names here start with "#157". The
# factory-update workflow installs no claude: the update runs with a PATH that has no claude (the stub gh, every
# other command), on the release of this repository.
echo "the update without claude, as in the factory-update workflow (#157)"
NOCLAUDE=$TMP/noclaude
mkdir -p "$NOCLAUDE"
for d in "${path_dirs[@]}"; do
  for f in "$d"/*; do n=${f##*/}; [ "$n" = claude ] || [ ! -x "$f" ] || [ -e "$NOCLAUDE/$n" ] || ln -s "$f" "$NOCLAUDE/$n"; done
done
fixture_f
PW=$(project 1.1.0)
UPATH=$NOCLAUDE UREL=$TMP/rel-repo update "$PW" "v$RV"
SW=$(section "$OUT")
# The section "From 1.1 to 1.2" of the UPDATING.md the project got, one line per sentence of its prose.
doc_sentences() {
  awk '/^## / {on = ($0 ~ /^## From 1\.1 to 1\.2([^0-9.]|$)/)} on' "$PW/.factory/core/docs/UPDATING.md" 2>/dev/null |
    awk '/^[[:space:]]*```/ {code = !code; next} !code && !/^#/' | sed -E 's/`//g; s/\*\*//g' |
    sed -E 's/([.!?])[[:space:]]+/\1\n/g'
}
DOC=$(doc_sentences)
p=""
add ran_ok
add is "runs of the ranking agent" "$(agent_runs)" 0
add is "MoSCoW labels of #11" "$(moscow_of 11)" ""
add line_re "$SW" '^#11 no priority: .+'
expect "#157 TC-012 factory update without claude leaves #11 without a MoSCoW label and lists it #11 no priority: with a reason" "$p"
p=""
[ -n "$DOC" ] || p+="the project's .factory/core/docs/UPDATING.md has no section From 1.1 to 1.2"$'\n'
grep -iE 'factory-update|workflow' <<<"$DOC" | grep -i 'ranking agent' |
  grep -qiE "cannot|can not|can't|does not run|doesn't run|never runs|is not run|will not run|won't run" ||
  p+="the project's UPDATING.md does not say that the factory-update workflow cannot run the ranking agent"$'\n'
grep -i 'factory update' <<<"$DOC" | grep -i 'local' | grep -i 'claude' | grep -qi 'before' ||
  p+="the project's UPDATING.md does not advise running factory update locally with claude before the merge"$'\n'
grep -i 'by hand' <<<"$DOC" | grep -qi 'no priority' ||
  p+="the project's UPDATING.md does not advise labelling the requests listed no priority by hand"$'\n'
expect "#157 TC-012 the project's UPDATING.md, shipped by the release, says the workflow cannot run the ranking agent and what to do instead" "$p"

# ==== #156: ai-dev is removed from pull requests too, and the notice gives one combined count ====
# The catalogue of #156 numbers its cases from TC-001, already used above: the names here start with "#156".
echo "ai-dev on issues and pull requests (#156)"
# fixture_p: open issue #42 (factory:implement, its run state in the project) and closed issue #43 carry ai-dev; so do
# merged pull request #44 and open pull request #45, each with a stage label, and closed, unmerged pull request #46.
fixture_p() {
  gh_reset
  labels_exist "${F_LABELS[@]}"
  issue 89 OPEN - type:request,priority:should 'Checkout'
  issue 42 OPEN 89 type:use-case,factory:implement,enhancement,ai-dev 'Pay by bank transfer'
  issue 43 CLOSED - type:use-case,ai-dev 'Old work'
  issue 44 MERGED - ai-dev,factory:implement 'ai-dev #42: Pay by bank transfer' true
  issue 45 OPEN - ai-dev,factory:test 'ai-dev #41: Refund' true
  issue 46 CLOSED - ai-dev 'ai-dev #40: Abandoned' true
}
state_of() { jq -r --argjson n "$1" '.[] | select(.number == $n) | .state' "$GH/issues.json"; }
AIDEV_PART() { part "$(section "$OUT")" 'The ai-dev label'; }
ai_dev_removals() { grep -E -- '--remove-label ([^ ]*,)?ai-dev' "$GH/changes"; }

fixture_p
PP=$(project 1.1.0)
update "$PP" v1.2.0 --summary "$TMP/summary-p.md"
SP=$(section "$OUT")
AP=$(AIDEV_PART)
p=""
add ran_ok
add is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" ""
add is "labels of #42" "$(labels_of 42)" "enhancement,factory:implement,type:use-case"
add is "comments on #42" "$(comments_of 42)" 0
add is "the run state of #42" "$(cat "$PP/docs/changes/2026-12-01-0900-issue-42-pay-by-bank-transfer/state.json")" '{"issue": 42, "stage": "implement", "round": 0}'
expect "#156 TC-001 ai-dev is removed from #42, #43, #44, #45 and #46; #42 keeps its other labels, gets no comment, its run state is unchanged" "$p"
p=""
add is "labels and state of #44" "$(labels_of 44) $(state_of 44)" "factory:implement MERGED"
add is "labels and state of #45" "$(labels_of 45) $(state_of 45)" "factory:test OPEN"
add is "labels and state of #46" "$(labels_of 46) $(state_of 46)" " CLOSED"
add is "comments on #44, #45 and #46" "$(comments_of 44) $(comments_of 45) $(comments_of 46)" "0 0 0"
expect "#156 TC-001 pull requests #44 (merged), #45 (open) and #46 (closed) keep their other labels and state and get no comment" "$p"
p=""
add line "$AP" 'ai-dev was removed from 5 issues and pull requests.'
add is "definitions of ai-dev" "$(jq '[.[] | select(.name == "ai-dev")] | length' "$GH/labels.json")" 1
expect "#156 TC-001 the notice says ai-dev was removed from 5 issues and pull requests; the repository still defines ai-dev" "$p"

p=""
add is "lines of the ai-dev entry that give a count" "$(grep -cE '[0-9]' <<<"$AP")" 1
add hasnt "the ai-dev entry" "$AP" '[0-9]+ issues\.?$'
add hasnt "the ai-dev entry" "$AP" '[0-9]+ pull requests?\.?$'
add hasnt "the ai-dev entry" "$AP" '[0-9]+ issues? and [0-9]+ pull'
expect "#156 TC-002 the ai-dev entry has exactly one count, the combined one, and never counts pull requests as issues or apart" "$p"

rerun "$PP" v1.2.0
p=""
add ran_ok
add no_changes
add line "$(AIDEV_PART)" 'No issue or pull request carried ai-dev.'
expect "#156 TC-009 the same update run again changes no issue or pull request and says No issue or pull request carried ai-dev." "$p"

fixture_p
jq 'map(if .number != 45 then .labels -= ["ai-dev"] else . end)' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
update "$(project 1.1.0)" v1.2.0
p=""
add ran_ok
add is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" ""
add is "labels of #45" "$(labels_of 45)" "factory:test"
add line "$(AIDEV_PART)" 'ai-dev was removed from 1 issues and pull requests.'
expect "#156 TC-003 when only pull request #45 carries ai-dev, it loses it and the notice says removed from 1 issues and pull requests" "$p"

fixture_p
jq 'map(.labels -= ["ai-dev"])' "$GH/issues.json" >"$GH/i.json" && mv "$GH/i.json" "$GH/issues.json"
update "$(project 1.1.0)" v1.2.0
p=""
add ran_ok
add line "$(AIDEV_PART)" 'No issue or pull request carried ai-dev.'
add is "ai-dev removals on GitHub" "$(ai_dev_removals)" ""
expect "#156 TC-004 when no issue or pull request carries ai-dev, the notice says so and no label is removed" "$p"
gh_reset
labels_exist "${F_LABELS[@]}"
update "$(project 1.1.0)" v1.2.0
S=$(section "$OUT")
p=""
add ran_ok
add is "the loose issues list" "$(part "$S" 'Loose issues')" none
add is "the ai-dev entry" "$(part "$S" 'The ai-dev label')" 'No issue or pull request carried ai-dev.'
add is "ai-dev removals on GitHub" "$(ai_dev_removals)" ""
expect "#156 TC-004 with no request, loose issue or work, the ai-dev entry says No issue or pull request carried ai-dev." "$p"

fixture_p
update "$(project 1.1.0)" v1.2.0 --dry-run
p=""
add ran_ok
add no_changes
add line "$(AIDEV_PART)" 'ai-dev would be removed from 5 issues and pull requests.'
expect "#156 TC-005 the dry run says ai-dev would be removed from 5 issues and pull requests and changes nothing on GitHub" "$p"

fixture_p
echo 'HTTP 502: pull requests refused by the test' >"$GH/refuse-pr-list"
update "$(project 1.1.0)" v1.2.0
AP=$(AIDEV_PART)
p=""
add ran_ok
add is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" "44 45 46"
add line "$AP" 'ai-dev was removed from 2 issues and pull requests.'
add line_re "$AP" '^pull requests failed: they could not be read.*HTTP 502: pull requests refused by the test'
expect "#156 TC-006 when the pull requests cannot be read, #42 and #43 lose ai-dev, the count is 2 and the reason is listed, exit 0" "$p"

for refused in 45 42; do
  fixture_p
  touch "$GH/refuse-edit-$refused"
  update "$(project 1.1.0)" v1.2.0
  AP=$(AIDEV_PART)
  p=""
  add ran_ok
  add is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" "$refused"
  add line_re "$AP" "^#$refused failed: .+"
  add line "$AP" 'ai-dev was removed from 4 issues and pull requests.'
  expect "#156 TC-007 a refused removal on #$refused is listed as failed, the four others lose ai-dev, the count is 4, exit 0" "$p"
done

SUMP=$(section "$(cat "$TMP/summary-p.md" 2>/dev/null)")
p=""
add line "$(part "$SUMP" 'The ai-dev label')" 'ai-dev was removed from 5 issues and pull requests.'
add is "the ai-dev entry of the summary file" "$(part "$SUMP" 'The ai-dev label')" "$(part "$SP" 'The ai-dev label')"
add is "the parts of the summary's section" "$(grep -E '^### ' <<<"$SUMP" | tr '\n' ';')" '### Request priorities;### AI requests opened;### Loose issues;### The ai-dev label;### What to review;'
expect "#156 TC-008 the --summary file holds the same combined ai-dev line as the printed notice, after the three lists" "$p"

fixture_p
PE=$(project 1.1.0)
UREL=$TMP/rel-repo update "$PE" "v$RV" --summary "$PE.s.md"
p=""
add ran_ok
add installed_at "$PE" "$RV"
add is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" ""
add line "$(part "$(section "$(cat "$PE.s.md" 2>/dev/null)")" 'The ai-dev label')" 'ai-dev was removed from 5 issues and pull requests.'
expect "#156 TC-011 factory update --summary to the release of this repository ($RV) removes ai-dev from #42 to #46 and says so in s.md" "$p"

# ==== #184: the migration deletes no label definition; priority:high/low leave issues only, ai-dev issues and pull requests ====
# The catalogue of #184 numbers its cases from TC-001, already used above: the names here start with "#184".
echo "label definitions and where labels are removed from (#184, FR-PRIOMIG-024)"
# fixture_d: fixture P, with owner requests #10 (priority:high) and #16 (priority:low), and open pull request #47
# carrying priority:high and ai-dev.
fixture_d() {
  fixture_p
  issue 10 OPEN - type:request,priority:high 'Export invoices'
  issue 16 OPEN - type:request,priority:low 'Print labels'
  issue 47 OPEN - priority:high,ai-dev 'ai-dev #10: Export invoices' true
}
# label_calls: the calls that delete or edit a label definition, through gh label, the REST API or GraphQL.
label_calls() {
  grep -E '^label (delete|edit)' "$GH/calls"
  grep -E '^api ' "$GH/calls" | grep -E '(^| )/?repos/[^ ]*/labels/' | grep -iE '(-X ?|--method[ =])(DELETE|PATCH)( |$)'
  grep -E '^api graphql' "$GH/calls" | grep -E 'deleteLabel|updateLabel'
}
# definitions_kept: what is wrong with the definitions of ai-dev, priority:high and priority:low after a run.
definitions_kept() {
  local l
  for l in ai-dev priority:high priority:low; do
    is "definitions of $l" "$(jq --arg n "$l" '[.[] | select(.name == $n)] | length' "$GH/labels.json")" 1
  done
}
# The checks bite: planted deletions through the REST API and gh label, and a rename through the REST API, are found by
# label_calls and leave the three definitions missing.
fixture_d
(cd "$TMP" && "$BIN/gh" api -X DELETE repos/owner/project/labels/ai-dev -R owner/project) >/dev/null
(cd "$TMP" && "$BIN/gh" label delete priority:low -R owner/project --yes) >/dev/null
(cd "$TMP" && "$BIN/gh" api repos/owner/project/labels/priority%3Ahigh --method PATCH -f new_name=priority:urgent -R owner/project) >/dev/null
p=""
add is "planted label calls found" "$(label_calls | grep -c .)" 3
add is "problems found by definitions_kept" "$(definitions_kept | grep -c .)" 3
expect "#184 TC-004 the checks find planted label deletions and a rename, through gh label and the REST API" "$p"

fixture_d
PD=$(project 1.1.0)
update "$PD" v1.2.0
p=""
add ran_ok
add is "calls that delete or edit a label definition (gh label, REST, GraphQL)" "$(label_calls)" ""
add definitions_kept
expect "#184 TC-004 the migration calls neither gh label delete nor gh label edit, and ai-dev, priority:high and priority:low are still defined" "$p"
p=""
add is "labels of #10" "$(labels_of 10)" "priority:must,type:request"
add is "labels of #16" "$(labels_of 16)" "priority:could,type:request"
add is "issues and pull requests carrying ai-dev" "$(carrying ai-dev)" ""
expect "#184 TC-005 priority:high and priority:low are removed from issues #10 and #16, ai-dev from every issue and pull request" "$p"
p=""
add is "labels of pull request #47" "$(labels_of 47)" "priority:high"
add is "pull request edits that remove a priority label" "$(grep -E '^pr edit' "$GH/changes" | grep -E -- '--remove-label ([^ ]*,)?priority:')" ""
expect "#184 TC-005 pull request #47 loses ai-dev and keeps priority:high: no pull request edit removes a priority label" "$p"

: >"$GH/calls"
rerun "$PD" v1.2.0
p=""
add ran_ok
add is "calls that delete or edit a label definition (gh label, REST, GraphQL)" "$(label_calls)" ""
add definitions_kept
expect "#184 TC-004 run again, the migration calls neither gh label delete nor gh label edit, and the three labels are still defined" "$p"

fixture_d
update "$(project 1.1.0)" v1.2.0 --dry-run
p=""
add ran_ok
add no_changes
add is "calls that delete or edit a label definition (gh label, REST, GraphQL)" "$(label_calls)" ""
add definitions_kept
expect "#184 TC-004 the dry run calls neither gh label delete nor gh label edit, and the three labels are still defined" "$p"

fixture_d
echo 'HTTP 502: pull requests refused by the test' >"$GH/refuse-pr-list"
touch "$GH/refuse-edit-42"
update "$(project 1.1.0)" v1.2.0
p=""
add ran_ok
add is "calls that delete or edit a label definition (gh label, REST, GraphQL)" "$(label_calls)" ""
add definitions_kept
add is "labels of #10" "$(labels_of 10)" "priority:must,type:request"
add is "labels of pull request #47" "$(labels_of 47)" "ai-dev,priority:high"
expect "#184 TC-004 with pull requests unreadable and a refused removal on #42, no label definition is deleted or edited" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
