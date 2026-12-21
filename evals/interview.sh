#!/usr/bin/env bash
# The interview of a skill, played turn by turn and checked (#154). Sourced by a scenario, or run directly:
#   bash evals/interview.sh check <transcript>
#   bash evals/interview.sh play <workdir> <first message>
# Needs only bash, jq, grep and the session command (INTERVIEW_CLAUDE, default claude). See evals/README.md.
# shellcheck shell=bash

INTERVIEW_MAX_ANSWERS=12

# interview_check <transcript>: one FAIL line per defect of the transcript, exit 1 when any; else "ok: <k> question
# turns". A turn is every assistant section with its number; ❓ and ➡️ are counted over the whole turn.
interview_check() {
  local file=$1 line role="" turn="" n t q r k=0 priority="" rc=0
  local header='^=== (assistant|owner) ([0-9]+)[[:space:]]*$'
  local -A text=()
  local order=()
  if [ -f "$file" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      if [[ $line =~ $header ]]; then
        role=${BASH_REMATCH[1]} turn=${BASH_REMATCH[2]}
        if [ "$role" = assistant ] && [ -z "${text[$turn]+set}" ]; then order+=("$turn"); text[$turn]=""; fi
        continue
      fi
      [ "$role" != assistant ] || text[$turn]+="$line"$'\n'
    done <"$file"
  fi
  [ ${#order[@]} -gt 0 ] || { echo "FAIL: no turns"; return 1; }
  for n in "${order[@]}"; do
    t=${text[$n]}
    q=$(grep -o '❓' <<<"$t" | wc -l)
    r=$(grep -o '➡' <<<"$t" | wc -l)
    if [ "$q" -eq 0 ]; then
      [ "$r" -eq 0 ] || { echo "FAIL: turn $n: recommendation without question"; rc=1; }
      continue
    fi
    k=$((k + 1))
    [ "$q" -eq 1 ] || { echo "FAIL: turn $n: more than one question ($q)"; rc=1; }
    [ "$r" -gt 0 ] || { echo "FAIL: turn $n: question without recommendation"; rc=1; }
    [ "$q" -gt 1 ] || [ "$r" -le 1 ] || { echo "FAIL: turn $n: more than one recommendation ($r)"; rc=1; }
    [ -n "$priority" ] || ! is_priority_question "$t" || priority=$n
  done
  [ "$k" -ge 3 ] || { echo "FAIL: fewer than three question turns ($k)"; rc=1; }
  [ -n "$priority" ] || { echo "FAIL: no priority question"; rc=1; }
  [ "$rc" = 1 ] || echo "ok: $k question turns"
  return "$rc"
}

# is_priority_question <text>: the text names each of must, should, could and wont, as whole words.
is_priority_question() {
  local w
  for w in must should could wont; do grep -qiw "$w" <<<"$1" || return 1; done
}

# interview_play <workdir> <first message>: one session of the session command, resumed turn after turn. After each
# turn holding a ❓ the owner answers yes, up to 12 answers; the session ends at the first turn without ❓.
# Writes <workdir>/transcript.md after every turn, and each call's output to <workdir>/session-<turn>.jsonl (.err).
# With LOG_DIR set (a run of evals/run.sh), each call's result line also goes to $LOG_DIR/session-<turn>.json, so
# the run's cost counts it. A call that fails, a turn without assistant message or no session id: an INFRA: line and status 99.
interview_play() {
  local dir=$1 msg=$2 turn=1 answers=0 sid="" id out m text
  local cmd=${INTERVIEW_CLAUDE:-claude} args msgs
  mkdir -p "$dir"
  : >"$dir/transcript.md"
  while :; do
    out=$dir/session-$turn.jsonl
    args=(-p "$msg" --model "${MODEL:-claude-opus-5-5}" --effort "${EFFORT:-medium}" --max-turns "${MAX_TURNS:-80}"
      --allowedTools "Read,Glob,Grep" --output-format stream-json --verbose)
    [ -z "$sid" ] || args+=(--resume "$sid")
    env -u GH_TOKEN -u GITHUB_TOKEN CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=1 "$cmd" "${args[@]}" >"$out" 2>"${out%.jsonl}.err" ||
      { echo "INFRA: turn $turn: the session call failed: $(tail -3 "${out%.jsonl}.err" | tr '\n' ' ')" >&2; return 99; }
    # The session id of the last call: the one to resume.
    id=$(jq -Rr 'fromjson? | .session_id? // empty' "$out" | head -1)
    sid=${id:-$sid}
    [ -n "$sid" ] || { echo "INFRA: turn $turn: no session id in the output" >&2; return 99; }
    interview_log_cost "$out" "$turn"
    mapfile -t msgs < <(jq -Rc 'fromjson? | select(.type? == "assistant")
      | [.message.content[]? | select(.type == "text") | .text] | join("\n") | select(length > 0)' "$out")
    [ ${#msgs[@]} -gt 0 ] || { echo "INFRA: turn $turn: no assistant message" >&2; return 99; }
    text=""
    for m in "${msgs[@]}"; do
      m=$(jq -r . <<<"$m")
      printf '=== assistant %s\n%s\n' "$turn" "$m" >>"$dir/transcript.md"
      text+="$m"$'\n'
    done
    grep -q '❓' <<<"$text" || return 0
    [ "$answers" -lt "$INTERVIEW_MAX_ANSWERS" ] || return 0
    printf '=== owner %s\nyes\n' "$turn" >>"$dir/transcript.md"
    answers=$((answers + 1)) turn=$((turn + 1)) msg=yes
  done
}

# interview_log_cost <call output> <turn>: the call's last result line (its cost) to $LOG_DIR/session-<turn>.json.
interview_log_cost() {
  local result
  [ -n "${LOG_DIR:-}" ] || return 0
  result=$(jq -Rc 'fromjson? | select(.type? == "result")' "$1" | tail -1)
  [ -z "$result" ] || { mkdir -p "$LOG_DIR"; printf '%s\n' "$result" >"$LOG_DIR/session-$2.json"; }
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  case ${1:-} in
    check) shift; interview_check "$@" ;;
    play) shift; interview_play "$@" ;;
    *) echo "usage: $0 check <transcript> | play <workdir> <first message>" >&2; exit 2 ;;
  esac
fi
