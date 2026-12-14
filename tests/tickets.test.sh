#!/usr/bin/env bash
# factory tickets: splits a request into use cases published with the owner's token. Offline: stub gh and claude.
set -euo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME FACTORY_LABEL

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); [ -n "${KEEP:-}" ] || trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else ko "$name"; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }

BIN=$WORK/bin; mkdir -p "$BIN"; GHLOG=$WORK/gh.log; export GHLOG
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >>"$GHLOG"
mode=$(cat "$GHLOG.mode" 2>/dev/null)
case "$1 $2" in
  "repo view") echo owner/repo ;;
  "api user") [ "$mode" = bot ] && { echo 'Resource not accessible by integration' >&2; exit 1; }; echo owner ;;
  "issue view")
    if [[ " $* " == *" author "* ]]; then echo owner
    elif [ "$mode" = could ]; then echo '{"number":5,"title":"Locate the phone","body":"I want to see where my phone is.","author":{"login":"owner"},"labels":[{"name":"type:request"},{"name":"priority:could"}],"comments":[]}'
    else echo '{"number":5,"title":"Locate the phone","body":"I want to see where my phone is.","author":{"login":"owner"},"comments":[]}'; fi ;;
  "issue create") n=$(( $(cat "$GHLOG.n" 2>/dev/null || echo 20) + 1 )); echo $n >"$GHLOG.n"
    echo "https://github.com/owner/repo/issues/$n" ;;
  "issue comment") cat >>"$GHLOG" ;;
  "api repos/{owner}/{repo}/issues/"*) [[ "$2" == */sub_issues ]] || echo 9$RANDOM ;;
  "api repos/owner/repo/issues/5/sub_issues?per_page=100") [ "$mode" = split ] && echo '#30' ;;
esac
exit 0
EOF
cat >"$BIN/claude" <<'EOF'
#!/usr/bin/env bash
out=$(sed -n 's/^- Write your result to \(.*\)$/\1/p' <<<"$2" | head -1)
printf '%s\n' "$2" >"$GHLOG.prompt"
if [ "$(cat "$GHLOG.mode" 2>/dev/null)" = questions ]; then echo '{"questions":"1. **Map** - Which map? Recommended: OpenStreetMap."}' >"$out"
else echo '{"tickets":[{"title":"Report the position","body":"**Outcome**\nThe server stores it.","depends_on":[]},{"title":"Show the position","body":"**Outcome**\nThe owner sees it.","depends_on":[1]}]}' >"$out"; fi
echo '{"result":"done","permission_denials":[]}'
EOF
chmod +x "$BIN/gh" "$BIN/claude"
export PATH="$BIN:$PATH"

R=$WORK/repo; mkdir -p "$R"; cd "$R"
G init -q -b main; echo base >README.md; G add -A; G commit -q -m init
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
printf 'project_tests() { :; }\n' >.factory/config.sh
run() { : >"$GHLOG"; rm -f "$GHLOG.n" "$GHLOG.prompt"; echo "$1" >"$GHLOG.mode"; FACTORY_LOG_DIR=$WORK/logs .factory/core/bin/factory tickets 5 >"$WORK/run.log" 2>&1; }

echo "tickets with the owner's token"
check "the run succeeds" run owner
check "two use cases are created" test "$(grep -c '^gh issue create' "$GHLOG")" = 2
check "titled with the request's number" grep -q 'issue create --title \[#5\] Report the position --label type:use-case' "$GHLOG"
check "the second is blocked by the first" bash -c "grep -A12 'title \[#5\] Show the position' '$GHLOG' | grep -q -- '- #21'"
check "each one starts with Part of" grep -q -- '--body Part of #5' "$GHLOG"
check "each one becomes a sub-issue of the request" test "$(grep -c 'issues/5/sub_issues -F' "$GHLOG")" = 2
check "the request is labelled type:request" grep -q 'issue edit 5 --add-label type:request' "$GHLOG"
check "the request gets the list" grep -q '#22 Show the position (blocked by #21)' "$GHLOG"
check "the agent has no GitHub write tool" bash -c "! grep -q 'Bash(gh' '$WORK/logs/tickets.json' 2>/dev/null"
check "the agent prompt is the ticket writer's" grep -q '## Ticket writer' "$GHLOG.prompt"

# #92: the use cases wait for the supervisor's queue, a dispatch or factory run <n>; nothing labels them to start.
uc_list() { awk '/^## Use cases of this request/ {on = 1} on' "$GHLOG"; } # the comment on the request and what follows
check "TC-018 no use case is created or labelled with ai-dev or a factory: label" \
  bash -c "! grep -E '^gh issue (create|edit) ' '$GHLOG' | grep -qE -- '(--label|--add-label) ([^ ]*,)?(ai-dev|factory:)'"
check "TC-018 the comment on the request says the use cases are launched by the supervisor's queue" \
  bash -c "grep -qiE \"supervisor.{0,2}s queue\" <<<\"\$1\"" _ "$(uc_list)"
check "TC-018 or one by one by dispatch or factory run <n>" \
  bash -c "grep -qi dispatch <<<\"\$1\" && grep -qE 'factory run <n>' <<<\"\$1\"" _ "$(uc_list)"
check "TC-018 and does not tell the owner to add a label" \
  bash -c "! grep -qiE 'ai-dev|(add|put|apply)[^.]{0,30}label' <<<\"\$1\"" _ "$(uc_list)"

# #93 (FR-REQPREP-010): only the request carries a priority; the use cases tickets creates carry none.
echo "a request labelled priority:could (#93)"
check "#93 TC-017 the run succeeds" run could
check "#93 TC-017 two use cases are created" test "$(grep -c '^gh issue create' "$GHLOG")" = 2
check "#93 TC-017 no use case is created with a priority: label" bash -c "! grep -E '^gh issue create ' '$GHLOG' | grep -qF 'priority:'"
check "#93 TC-017 no later edit adds a priority: label" bash -c "! grep -E '^gh (issue edit|label create) ' '$GHLOG' | grep -qF 'priority:'"
check "#93 TC-017 the request keeps its own priority label" bash -c "! grep -qE -- '--remove-label [^ ]*priority:' '$GHLOG'"

echo "the workflow's own token"
fails() { ! run "$1"; }
check "the run fails" fails bot
check "naming FACTORY_TOKEN" grep -q 'set the secret FACTORY_TOKEN' "$WORK/run.log"
check "no agent ran and no issue was created" bash -c "! grep -q 'issue create' '$GHLOG' && [ ! -e '$GHLOG.prompt' ]"

echo "open questions"
check "the run succeeds" run questions
check "nothing is created" bash -c "! grep -q 'issue create' '$GHLOG'"
check "the questions go to the request" grep -q 'Which map' "$GHLOG"
check "TC-018 with no use case produced, nothing tells the owner to add a label" bash -c "! grep -qiE 'ai-dev|(add|put|apply)[^.]{0,30}label' '$GHLOG'"

echo "a request already split"
check "the run succeeds" run split
check "nothing is created" bash -c "! grep -q 'issue create' '$GHLOG'"
check "it says why" grep -q 'already has sub-issues (#30)' "$GHLOG"

check "the workflow fails without FACTORY_TOKEN" grep -q "if: env.GH_TOKEN == ''" "$ROOT/templates/github/workflows/factory-tickets.yml"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
