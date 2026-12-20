#!/usr/bin/env bash
# The evaluation of the /factory-request interview (#154): the turn checks of evals/interview.sh on recorded
# transcripts (tests/fixtures/interview/), and its session player against a stub session command (INTERVIEW_CLAUDE)
# that answers from scripted replies and logs every call. Offline: no GitHub, no Claude; a `claude` first on PATH
# records any call, and the file fails when one happened.
set -uo pipefail
unset -v FACTORY_HOME FACTORY_LABEL FACTORY_EVENT INTERVIEW_CLAUDE LOG_DIR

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
FIX=$ROOT/tests/fixtures/interview

# Any call to a real claude is recorded (TC-012).
mkdir -p "$TMP/trap"
cat >"$TMP/trap/claude" <<EOF
#!/usr/bin/env bash
echo "claude \$*" >>"$TMP/claude-called"
exit 1
EOF
chmod +x "$TMP/trap/claude"
export PATH="$TMP/trap:$PATH"

# ---- the turn checks ----
check_out() { # check_out <transcript>: the checks on a transcript; output in $OUT, exit status in $RC
  OUT=$(bash evals/interview.sh check "$1" 2>&1)
  RC=$?
}
passes() { # the last check passed and reported no failure
  [ "$RC" = 0 ] || printf 'exit status %s, expected 0:\n%s\n' "$RC" "$OUT"
  ! grep -q 'FAIL' <<<"$OUT" || printf 'a failure is reported:\n%s\n' "$OUT"
}
fails_with() { # fails_with <regex>: the last check exited 1 and printed a FAIL line matching ^FAIL: <regex>
  [ "$RC" = 1 ] || printf 'exit status %s, expected 1:\n%s\n' "$RC" "$OUT"
  grep -qE "^FAIL: $1" <<<"$OUT" || printf 'no line matches /^FAIL: %s/:\n%s\n' "$1" "$OUT"
}
transcript() { cat >"$TMP/$1.md"; } # transcript <name> < text: a transcript written for one case, in $TMP

echo "the turn checks on recorded transcripts"
check_out "$FIX/conforming.md"
p=""
add passes
expect "TC-001 a transcript of four question turns, each with one ❓ and one ➡️, a priority question and a closing turn passes" "$p"

check_out "$FIX/three-turns.md"
p=""
add passes
expect "TC-002 exactly three question turns, the priority question in the third, pass" "$p"

check_out "$FIX/two-in-message.md"
p=""
add fails_with 'turn 2: more than one question'
expect "TC-003 two ❓ and two ➡️ in one message of turn 2 fail, naming turn 2 and \"more than one question\"" "$p"

check_out "$FIX/two-in-turn.md"
p=""
add fails_with 'turn 3: more than one question'
expect "TC-004 two messages of turn 3, each with one ❓, fail, naming turn 3 and \"more than one question\"" "$p"

check_out "$FIX/no-recommendation.md"
p=""
add fails_with 'turn 2: question without recommendation'
expect "TC-005 a ❓ without ➡️ in turn 2 fails, naming turn 2 and \"question without recommendation\", though other turns have one" "$p"

check_out "$FIX/no-priority.md"
p=""
add fails_with 'no priority question'
expect "TC-006 four question turns, none naming must, should, could and wont (one names only must and should), fail with \"no priority question\"" "$p"

check_out "$FIX/two-question-turns.md"
p=""
add fails_with 'fewer than three question turns'
expect "TC-007 two question turns and a closing turn fail with \"fewer than three question turns\"" "$p"

transcript one-question-turn <<'EOF'
=== assistant 1
❓ What priority does this request have: must, should, could or wont?
➡️ Recommended: should.
=== owner 1
yes
=== assistant 2
Here is the request and its use cases, ready to create.
EOF
transcript zero-question-turns <<'EOF'
=== assistant 1
Here is the request and its use cases, ready to create.
EOF
p=""
check_out "$TMP/one-question-turn.md"
add fails_with 'fewer than three question turns'
check_out "$TMP/zero-question-turns.md"
add fails_with 'fewer than three question turns'
expect "TC-007 one question turn, and zero question turns, fail with \"fewer than three question turns\"" "$p"

check_out "$FIX/recommendation-in-closing.md"
p=""
add fails_with 'turn 5: recommendation without question'
expect "TC-008 a ➡️ in the closing turn 5, which has no ❓, fails, naming turn 5 and \"recommendation without question\"" "$p"

transcript recommendation-in-middle <<'EOF'
=== assistant 1
❓ How long is a saved cart kept?
➡️ Recommended: 30 days.
=== owner 1
yes
=== assistant 2
➡️ I suggest we go on with the sharing of carts.
=== owner 2
yes
=== assistant 3
❓ What priority does this request have: must, should, could or wont?
➡️ Recommended: should.
=== owner 3
yes
=== assistant 4
❓ Can a saved cart be shared with another shopper?
➡️ Recommended: no.
=== owner 4
yes
=== assistant 5
❓ What happens to a saved line whose item left the shop?
➡️ Recommended: the line is dropped.
=== owner 5
yes
=== assistant 6
Here is the request and its use cases, ready to create.
EOF
check_out "$TMP/recommendation-in-middle.md"
p=""
add fails_with 'turn 2: recommendation without question'
expect "TC-008 a ➡️ in a turn without ❓ in the middle of the session is reported with its turn" "$p"

check_out "$FIX/two-recommendations.md"
p=""
add fails_with 'turn 3: more than one recommendation'
expect "TC-009 one ❓ and two ➡️ in turn 3 fail, naming turn 3 and \"more than one recommendation\"" "$p"

: >"$TMP/empty.md"
p=""
check_out "$TMP/empty.md"
add fails_with 'no turns'
check_out "$FIX/no-turns.md"
add fails_with 'no turns'
check_out "$TMP/missing.md"
add fails_with 'no turns'
expect "TC-010 an empty transcript, one with no section and a missing one fail with \"no turns\" and exit status 1, not a crash" "$p"

check_out "$FIX/several-defects.md"
p=""
add fails_with 'turn 2: more than one question'
add fails_with 'no priority question'
bad=$(grep 'FAIL' <<<"$OUT" | grep -vE '^FAIL: (turn [0-9]+: )?[a-z][a-z ]+[a-z]')
[ -z "$bad" ] || p+="a failure without its turn or reason: $bad"$'\n'
expect "TC-011 several defects are each reported, every one with its turn or reason (turn 2 two ❓, no priority question)" "$p"

# ---- the session player ----
# The stub session: call n answers with the lines of $STUB_DIR/reply-<n> (else reply-default), one assistant message
# per line, in stream-json under the session id sess-1, then a result line costing 0.25; it fails when
# $STUB_DIR/fail-<n> exists. Each call is one line of $STUB_DIR/calls, its arguments quoted.
STUB=$TMP/stub-session
cat >"$STUB" <<'EOF'
#!/usr/bin/env bash
d=$STUB_DIR
n=1
[ ! -f "$d/calls" ] || n=$(($(wc -l <"$d/calls") + 1))
{ printf '%q ' "$@"; echo; } >>"$d/calls"
[ ! -e "$d/fail-$n" ] || { echo "stub: call $n fails" >&2; exit 1; }
f=$d/reply-$n
[ -f "$f" ] || f=$d/reply-default
while IFS= read -r line; do
  jq -cn --arg t "$line" '{type: "assistant", session_id: "sess-1", message: {content: [{type: "text", text: $t}]}}'
done <"$f"
jq -cn '{type: "result", subtype: "success", session_id: "sess-1", is_error: false, result: "", total_cost_usd: 0.25}'
EOF
chmod +x "$STUB"
export INTERVIEW_CLAUDE=$STUB
NEED="/factory-request Shoppers want to save their cart for later."
QUESTION='❓ How long is a saved cart kept? ➡️ Recommended: 30 days.'
PRIORITY='❓ What priority does this request have: must, should, could or wont? ➡️ Recommended: should.'
CLOSING='Here is the request and its use cases, ready to create.'

session() { # session <name>: a fresh stub folder and work folder; STUB_DIR and W set
  export STUB_DIR=$TMP/$1/stub
  W=$TMP/$1/work
  mkdir -p "$STUB_DIR" "$W"
}
play() { # play: the player on $W with the need; output in $W.out, exit status in $PRC
  bash evals/interview.sh play "$W" "$NEED" >"$W.out" 2>&1
  PRC=$?
}
calls() { if [ -f "$STUB_DIR/calls" ]; then wc -l <"$STUB_DIR/calls"; else echo 0; fi; }
answers() { grep -c -- '-p yes ' "$STUB_DIR/calls" 2>/dev/null || true; }
played() { [ "$PRC" = 0 ] || printf 'the player exited with %s:\n%s\n' "$PRC" "$(tail -5 "$W.out")"; }

echo "the session player"
session three
printf '%s\n' "$QUESTION" >"$STUB_DIR/reply-1"
printf '%s\n' "$PRIORITY" >"$STUB_DIR/reply-2"
printf '%s\n' "$QUESTION" >"$STUB_DIR/reply-3"
printf '%s\n' "$CLOSING" >"$STUB_DIR/reply-4"
play
p=""
add played
[ "$(calls)" = 4 ] || p+="$(calls) calls to the session, expected 4 (three answers, then the closing turn ends it)"$'\n'
[ "$(answers)" = 3 ] || p+="the answer yes was sent $(answers) times, expected 3"$'\n'
first=$(sed -n 1p "$STUB_DIR/calls" 2>/dev/null)
grep -qF -- "$(printf '%q' "$NEED")" <<<"$first" || p+="the first call does not send the need: $first"$'\n'
! grep -qF -- '--resume' <<<"$first" || p+="the first call resumes a session: $first"$'\n'
for n in 2 3 4; do
  line=$(sed -n "${n}p" "$STUB_DIR/calls" 2>/dev/null)
  grep -qF -- '--resume sess-1 ' <<<"$line" || p+="call $n does not resume the session sess-1: $line"$'\n'
done
expect "TC-013 three question turns then a closing one: yes is sent 3 times, each resuming the same session, and the session ends" "$p"

session cap
printf '%s\n' "$PRIORITY" >"$STUB_DIR/reply-default"
play
p=""
add played
[ "$(calls)" = 13 ] || p+="$(calls) calls to the session, expected 13"$'\n'
[ "$(answers)" = 12 ] || p+="the answer yes was sent $(answers) times, expected 12"$'\n'
grep -qx '=== owner 12' "$W/transcript.md" 2>/dev/null || p+="the transcript has no 12th owner answer"$'\n'
! grep -qx '=== owner 13' "$W/transcript.md" 2>/dev/null || p+="the transcript has a 13th owner answer"$'\n'
grep -qx '=== assistant 13' "$W/transcript.md" 2>/dev/null || p+="the transcript has no 13th assistant turn"$'\n'
check_out "$W/transcript.md"
[ "$RC" = 0 ] || p+="the checks on the capped transcript exited with $RC: $OUT"$'\n'
expect "TC-014 a session that always asks stops after 12 answers (13 turns), and the checks run on that transcript" "$p"

session transcript
printf '%s\n' "$QUESTION" >"$STUB_DIR/reply-1"
printf '%s\n' 'I looked at src/cart.mjs.' '❓ Can a saved cart be shared? ➡️ Recommended: no.' >"$STUB_DIR/reply-2"
printf '%s\n' "$CLOSING" >"$STUB_DIR/reply-3"
play
p=""
add played
want="=== assistant 1
$QUESTION
=== owner 1
yes
=== assistant 2
I looked at src/cart.mjs.
=== assistant 2
❓ Can a saved cart be shared? ➡️ Recommended: no.
=== owner 2
yes
=== assistant 3
$CLOSING"
got=$(grep -v '^[[:space:]]*$' "$W/transcript.md" 2>/dev/null)
[ "$got" = "$want" ] || p+="the transcript differs:"$'\n'"$(diff <(echo "$want") <(echo "$got"))"$'\n'
expect "TC-015 the transcript holds each assistant message and each owner answer in order, by turn, both messages of turn 2 kept" "$p"

# The run's cost (evals/run.sh adds .total_cost_usd over logs/*.json) counts every call of the session.
session cost
printf '%s\n' "$QUESTION" >"$STUB_DIR/reply-1"
printf '%s\n' "$PRIORITY" >"$STUB_DIR/reply-2"
printf '%s\n' "$CLOSING" >"$STUB_DIR/reply-3"
LOG_DIR=$TMP/cost/logs play
p=""
add played
logs=$(find "$TMP/cost/logs" -name '*.json' -printf '%f\n' 2>/dev/null | sort | tr '\n' ' ')
[ "$logs" = "session-1.json session-2.json session-3.json " ] ||
  p+="the logs hold [$logs], expected session-1.json session-2.json session-3.json"$'\n'
for n in 1 2 3; do
  f=$TMP/cost/logs/session-$n.json
  [ "$(jq -r '"\(.type) \(.session_id) \(.total_cost_usd)"' "$f" 2>/dev/null)" = "result sess-1 0.25" ] ||
    p+="session-$n.json does not hold the result line of call $n: $(head -c 200 "$f" 2>/dev/null)"$'\n'
done
expect "TC-015 with LOG_DIR set, each turn's result line goes to \$LOG_DIR/session-<turn>.json, so the run's cost counts the whole session" "$p"

p=""
stray=$(find "$TMP/three" "$TMP/transcript" -name 'session-*.json' 2>/dev/null)
[ -z "$stray" ] || p+="result lines were written without LOG_DIR: $stray"$'\n'
expect "TC-015 without LOG_DIR, no session-<turn>.json is written" "$p"

session no-start
: >"$STUB_DIR/fail-1"
play
p=""
[ "$PRC" = 99 ] || p+="the player exited with $PRC, expected 99 (infrastructure): $(tail -3 "$W.out")"$'\n'
grep -q '^INFRA: ' "$W.out" || p+="no INFRA: line: $(tail -3 "$W.out")"$'\n'
expect "TC-016 a session that fails to start is an infrastructure error (status 99, an INFRA: line), not a failure" "$p"

session resume-fails
printf '%s\n' "$QUESTION" >"$STUB_DIR/reply-default"
: >"$STUB_DIR/fail-3"
play
p=""
[ "$PRC" = 99 ] || p+="the player exited with $PRC, expected 99 (infrastructure): $(tail -3 "$W.out")"$'\n'
grep -q '^INFRA: ' "$W.out" || p+="no INFRA: line: $(tail -3 "$W.out")"$'\n'
grep -qx '=== assistant 2' "$W/transcript.md" 2>/dev/null || p+="the partial transcript lost turn 2"$'\n'
! grep -qx '=== assistant 3' "$W/transcript.md" 2>/dev/null || p+="the transcript has a turn 3 that never answered"$'\n'
expect "TC-016 a failing resume on turn 3 is an infrastructure error and the partial transcript (turns 1 and 2) is kept" "$p"

session defect
printf '%s\n' "$QUESTION" >"$STUB_DIR/reply-1"
printf '%s\n' '❓ Can a saved cart be shared? ➡️ Recommended: no. ❓ Is it shown on the cart page? ➡️ Recommended: yes.' >"$STUB_DIR/reply-2"
printf '%s\n' "$PRIORITY" >"$STUB_DIR/reply-3"
printf '%s\n' "$CLOSING" >"$STUB_DIR/reply-4"
play
p=""
add played
check_out "$W/transcript.md"
add fails_with 'turn 2: more than one question'
# The scenario's check, as evals/run.sh calls it: its first FAIL line becomes the run's reason in the summary.
scen=$( (cd "$W" && export EVAL_RUN_DIR="$W" EVALS_DIR="$ROOT/evals" &&
  source "$ROOT/evals/lib.sh" && source "$ROOT/evals/scenarios/skill-request-interview/scenario.sh" && check) 2>&1)
src=$?
[ "$src" != 0 ] || p+="the scenario's check passed a session whose turn 2 holds two ❓"$'\n'
grep -m1 'FAIL' <<<"$scen" | grep -qE 'turn 2: more than one question' ||
  p+="the scenario's first FAIL line does not name turn 2 and the reason: $(grep -m1 'FAIL' <<<"$scen" || tail -2 <<<"$scen")"$'\n'
expect "TC-017 a played session whose turn 2 holds two ❓ fails the scenario, its reason naming turn 2 and \"more than one question\"" "$p"

# ---- offline ----
p=""
[ ! -e "$TMP/claude-called" ] || p+="claude was called: $(head -3 "$TMP/claude-called")"$'\n'
expect "TC-012 the checks and the player run without any claude: no call to claude happened" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
