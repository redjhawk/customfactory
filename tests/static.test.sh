#!/usr/bin/env bash
# Static checks of the factory's text: skills, prompts and documentation agree with each other and with the code.
# Offline and free; the behaviour of the text is measured by evals/ (real agents).
set -uo pipefail
# The tests build their own repositories: a FACTORY_HOME exported by a factory run (its own config.sh) must not leak into them.
unset -v FACTORY_HOME

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT" || exit 1
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
expect() { local name=$1 problems=$2; if [ -z "$problems" ]; then ok "$name"; else ko "$name"; sed 's/^/       /' <<<"$problems"; fi; }
front() { awk 'NR == 1 && $0 != "---" {exit} NR > 1 && $0 == "---" {exit} NR > 1' "$1"; } # frontmatter lines
field() { front "$1" | sed -n "s/^$2:[[:space:]]*//p" | head -1; }

# The skills a person invokes by hand: no description in the agent's context, never fired by the model.
USER_INVOKED="factory-request factory-decision"

echo "skills"
p=""
for d in skills/*/; do
  s=$(basename "$d") f="$d/SKILL.md"
  [ -f "$f" ] || { p+="$s: no SKILL.md"$'\n'; continue; }
  [ "$(head -1 "$f")" = --- ] || p+="$s: no frontmatter"$'\n'
  [ "$(field "$f" name)" = "$s" ] || p+="$s: name is '$(field "$f" name)', not the folder name"$'\n'
  case $s in factory-*) ;; *) p+="$s: not prefixed factory- (it could collide with a project skill)"$'\n' ;; esac
  [ -n "$(field "$f" description)" ] || p+="$s: empty description"$'\n'
  if [[ " $USER_INVOKED " == *" $s "* ]]; then
    [ "$(field "$f" disable-model-invocation)" = true ] || p+="$s: interactive, so it must be user-invoked (disable-model-invocation: true)"$'\n'
  else
    [ -z "$(field "$f" disable-model-invocation)" ] || p+="$s: model-invoked skills keep their description reachable"$'\n'
  fi
done
expect "every skill has a valid frontmatter, its folder's name and the factory- prefix" "$p"

p=""
for f in skills/*/*.md core/docs/*.md docs/*.md README.md; do
  for link in $(grep -oE '\]\([^)#: ]+\)' "$f" | sed 's/^](//; s/)$//'); do
    [ -e "$(dirname "$f")/$link" ] || p+="$f: broken link $link"$'\n'
  done
done
expect "relative links resolve" "$p"

p=""
for f in $(grep -rlE 'Copied from mattpocock/skills' skills core); do
  [ -f "$(dirname "$f")/LICENSE.md" ] || [[ $f == core/* ]] || p+="$f: copied text without LICENSE.md beside it"$'\n'
done
for f in skills/*/LICENSE.md; do grep -q 'Permission is hereby granted' "$f" || p+="$f: not the license text"$'\n'; done
expect "copied third-party text travels with its license" "$p"

echo "prompts"
used=$( { grep -ohE 'run_(agent|stage) [a-z-]+' core/bin/*.sh | awk '{print $2}'
          grep -q 'for a in spec standards' core/bin/factory.sh && grep -q 'run_agent "review-\$a"' core/bin/factory.sh && printf 'review-spec\nreview-standards\n'
          grep -ohE 'prompts/[a-z-]+\.md' core/bin/*.sh | sed 's|prompts/||; s|\.md$||'; } | sort -u)
p=""
for f in core/prompts/*.md; do n=$(basename "$f" .md); [ "$n" = common ] || grep -qx "$n" <<<"$used" || p+="core/prompts/$n.md is used by no script"$'\n'; done
for n in $used; do [ "$n" = '$name' ] || [ -f "core/prompts/$n.md" ] || p+="the scripts run prompt '$n', which does not exist"$'\n'; done
expect "every prompt is used, and every prompt the scripts run exists" "$p"

p=""
listed=$(sed -n 's/.*that stage.s prompt (\(.*\))\..*/\1/p' templates/local/README.md | grep -oE '`[a-z-]+`' | tr -d '`' | sort)
actual=$(ls core/prompts | sed 's/\.md$//' | grep -vx common | sort)
[ "$listed" = "$actual" ] || p="local/README.md lists: $(tr '\n' ' ' <<<"$listed")"$'\n'"core/prompts has:    $(tr '\n' ' ' <<<"$actual")"
expect "the local extensions README names every stage prompt" "$p"

# The JSON an agent is told to write and the JSON the scripts read must have the same keys.
keys_in_prompt() { grep -E '^`[{[]' "core/prompts/$1.md" | grep -oE '"[a-z_]+":' | tr -d '":' | sort -u; }
keys_in_code() { # keys the named functions read: .key after a jq path
  bash -c "source core/bin/lib.sh; source core/bin/gates.sh; FACTORY_BIN=core/bin; $(sed -n '/^stage_[a-z]*() {/,/^}/p; /^post_review() {/,/^}/p; /^create_followups() {/,/^}/p' core/bin/factory.sh); declare -f $2" |
    grep -oE '\.(\[\])?\.?[a-z_]+' | grep -oE '[a-z_]+$' | sort -u
}
contract() { # contract <prompt> <functions> <keys the code needs>
  local need=$3 k p=""
  for k in $need; do keys_in_prompt "$1" | grep -qx "$k" || p+="$1.md does not ask for '$k', which the code reads"$'\n'; done
  for k in $(keys_in_prompt "$1"); do keys_in_code "$1" "$2" | grep -qx "$k" || p+="$1.md asks for '$k', which no code in $2 reads"$'\n'; done
  printf '%s' "$p"
}
expect "triage: prompt and validator agree" "$(contract triage 'validate_triage create_followups stage_triage' 'id blocking reason followup consequence title todo kind')"
expect "verify: prompt and gate agree" "$(contract verify 'gate_verify stage_verify' 'steps findings status blocking body')"
for a in review-spec review-standards; do
  expect "$a: prompt and the posted review agree" "$(contract "$a" 'post_review stage_triage merge_reviews' 'file line category body')"
done

echo "evaluations"
p=""
covered=$(sed -n 's/^COVERS="\(.*\)"/\1/p' evals/scenarios/*/scenario.sh | tr ' ' '\n' | sort -u)
for f in core/prompts/*.md; do grep -qx "prompt:$(basename "$f" .md)" <<<"$covered" || p+="prompt $(basename "$f" .md) has no evaluation scenario"$'\n'; done
# Prompts that live in code: the supervisor's ranking of the queue.
grep -qx "prompt:rank" <<<"$covered" || p+="the supervisor's ranking prompt (prompt:rank) has no evaluation scenario"$'\n'
for d in skills/*/; do grep -qx "skill:$(basename "$d")" <<<"$covered" || p+="skill $(basename "$d") has no evaluation scenario"$'\n'; done
for c in $covered; do
  case $c in
    prompt:rank) ;;
    prompt:*) [ -f "core/prompts/${c#prompt:}.md" ] || p+="a scenario covers $c, which does not exist"$'\n' ;;
    skill:*) [ -d "skills/${c#skill:}" ] || p+="a scenario covers $c, which does not exist"$'\n' ;;
    *) p+="unknown cover $c"$'\n' ;;
  esac
done
for f in evals/scenarios/*/scenario.sh; do
  grep -q '^COVERS=' "$f" || p+="$f declares no COVERS"$'\n'
  for fn in setup act check; do grep -q "^$fn() {" "$f" || p+="$f has no $fn()"$'\n'; done
done
expect "every prompt and every skill has at least one evaluation scenario" "$p"

p=$(bash -c '
  source core/bin/lib.sh
  source examples/monorepo/config.sh
  out=$(check_components) || { echo "$out"; exit 0; }
  for c in $(component_names); do
    ( activate_component "$c" >/dev/null || exit 1
      root=$(component_root "$c")
      for x in "${FACTORY_CODE_PATHS[@]}"; do case $x in "$root"*) ;; *) echo "component $c: $x is outside $root" ;; esac; done
      case $FACTORY_TEST_FILE_PATTERN in "^$root"*) ;; *) echo "component $c: its test pattern does not start at its root" ;; esac
    ) || echo "component $c does not activate"
  done' 2>&1)
expect "the monorepo example declares valid components, each inside its root" "$p"

echo "documentation"
p=""
for s in $(sed -n 's/^STAGES=(\(.*\))/\1/p' core/bin/factory.sh); do grep -q "\`$s\`" core/docs/WORKFLOW.md || p+="WORKFLOW.md does not describe stage $s"$'\n'; done
expect "WORKFLOW.md describes every stage" "$p"
p=$(diff <(tail -n +4 templates/config.sh) <(tail -n +3 templates/config.example.sh) | head -5)
expect "the config seed and the config reference carry the same settings" "$p"
p=""
for v in $(grep -ohE '\$\{?FACTORY_[A-Z_]+' core/bin/*.sh core/bin/supervisor.mjs | tr -d '${' | sort -u) $(grep -ohE 'process\.env\.FACTORY_[A-Z_]+' core/bin/supervisor.mjs | sed 's/process\.env\.//' | sort -u); do
  case $v in FACTORY_HOME|FACTORY_BIN|FACTORY_PUSH|FACTORY_GH_TOKEN|FACTORY_MARKER|FACTORY_SKILLS_DIR) continue ;; esac
  grep -q "$v" templates/config.example.sh core/docs/*.md templates/github/workflows/*.yml || p+="$v is read by the code but documented nowhere"$'\n'
done
expect "every setting the code reads is documented" "$p"

p=""
while IFS=$'\t' read -r provider _; do
  grep -qF "| $provider |" core/docs/WORKFLOW.md || p+="limits.tsv names $provider, which WORKFLOW.md's account-limits table does not"$'\n'
done < <(grep -v '^#' core/limits.tsv)
expect "WORKFLOW.md lists every provider of limits.tsv" "$p"

# Folder command rules (#103): Bash(<prefix>/:*) matches no command under the folder; Bash(<prefix>/*) does.
p=""
for f in docs/MONOREPOS.md examples/monorepo/config.sh; do
  grep -qF 'Bash(bash tools/tests/*)' "$f" || p+="$f does not show Bash(bash tools/tests/*)"$'\n'
  ! grep -qF 'Bash(bash tools/tests/:*)' "$f" || p+="$f shows the folder command rule Bash(bash tools/tests/:*)"$'\n'
done
tc022=$p
expect "TC-022 the monorepo guide and example grant a folder of scripts with the working form" "$p"

# Only the texts that explain the problem, the code that fixes or reports it, its tests and the specifications
# may show a folder command rule; the project's own installation (.factory/, .agents/, .claude/) is not the factory's.
p=$(git ls-files --cached --others --exclude-standard |
  grep -E '\.md$|^(examples|templates|core|skills)/' |
  grep -vE '^(docs/CONFIGURATION\.md|core/docs/UPDATING\.md|install\.sh|core/bin/doctor\.sh|CHANGELOG\.md|docs/GLOSSARY\.md|docs/FUNCTIONAL_SPECIFICATIONS\.md)$' |
  grep -vE '^(tests|docs/specifications|docs/use-cases|docs/changes|docs/adr|\.factory|\.agents|\.claude|evals/results)/' |
  while IFS= read -r f; do [ -f "$f" ] && grep -nE 'Bash\([^()]*/:\*\)' "$f" | sed "s|^|$f:|"; done)
tc023=$p
expect "TC-023 no documentation, example or template shows a folder command rule except to explain it" "$p"

p=""
grep -qF 'Bash(<prefix>/*)' docs/CONFIGURATION.md || p+="docs/CONFIGURATION.md does not show Bash(<prefix>/*)"$'\n'
grep -F 'Bash(<prefix>/:*)' docs/CONFIGURATION.md | grep -qiE 'match(es)? (nothing|no command)' ||
  p+="docs/CONFIGURATION.md does not say that Bash(<prefix>/:*) matches nothing under the folder"$'\n'
expect "TC-024 CONFIGURATION.md says how to grant a folder of scripts and why /:* does not work" "$p"

p=""
grep -i 'folder command rule' core/docs/UPDATING.md | grep -i 'rewrit' | grep -qi 'notice' ||
  p+="core/docs/UPDATING.md does not say that an update rewrites folder command rules and lists them in its notice"$'\n'
p+=$(grep -E '^\|.*\.factory/config\.sh' core/docs/UPDATING.md | grep -i 'never touched' | grep -vi 'folder command rule' |
  sed 's/^/core\/docs\/UPDATING.md says config.sh is never touched, without the exception: /')
expect "TC-025 UPDATING.md says an update rewrites folder command rules" "$p"

# The folder command rules entry belongs to the release that brought it (0.10.0), not to whichever section is on top (#115).
changelog_section() { # changelog_section <file> <version>: the "## <version>" section, heading to the next "## " heading
  awk -v v="$2" '/^## / {on = (index($0, "## " v) == 1 && (length($0) == length("## " v) || substr($0, length("## " v) + 1, 1) == " "))} on' "$1"
}
folder_rules_entry_problem() { # folder_rules_entry_problem <file>: empty when its 0.10.0 section mentions folder command rules
  changelog_section "$1" 0.10.0 | grep -qi 'folder command rule' || echo "the ## 0.10.0 section of $1 has no entry on folder command rules"
}

p=$(folder_rules_entry_problem CHANGELOG.md)
tc026=$p
expect "TC-026 CHANGELOG.md has an entry for folder command rules" "$p"

tmp=$(mktemp -d)
cat >"$tmp/newer.md" <<'EOF'
# Changelog

## 0.12.0 — 2027-01-02

### Changes

- A change about progress comments.

## 0.11.0 — 2026-12-11

### Changes

- Every issue now has a progress comment.

## 0.10.0 — 2026-12-10

### Changes

- `factory update` fixes folder command rules in `.factory/config.sh`.

## 0.9.0 — 2026-12-10

- Log groups.
EOF
p=$(folder_rules_entry_problem "$tmp/newer.md")
expect "TC-027 the folder rules check passes when newer sections above 0.10.0 do not mention folder command rules" "$p"

cat >"$tmp/elsewhere.md" <<'EOF'
# Changelog

## Unreleased

- Folder command rules are mentioned here.

## 0.11.0 — 2026-12-11

- Nothing changes for folder command rules.

## 0.10.0 — 2026-12-10

### Changes

- `factory doctor` warns about stale settings.

## 0.9.0 — 2026-12-10

- Folder command rules mentioned in an older section too.
EOF
p=$(folder_rules_entry_problem "$tmp/elsewhere.md")
[ -n "$p" ] && grep -qF '0.10.0' <<<"$p" && p="" || p="a mention outside ## 0.10.0 satisfied the check, or its message does not name 0.10.0: '$p'"
expect "TC-028 the folder rules check fails, naming 0.10.0, when only another section mentions folder command rules" "$p"

cat >"$tmp/missing.md" <<'EOF'
# Changelog

## 0.11.0 — 2026-12-11

- Something about 0.10.0 folder command rules in a bullet.

### 0.10.0

- Folder command rules under a third-level heading.

## 0.10.1 — 2026-12-10

- Folder command rules in a patch release.

## 0.9.0 — 2026-12-10

- Log groups.
EOF
p=$(folder_rules_entry_problem "$tmp/missing.md")
[ -n "$p" ] && grep -qF '0.10.0' <<<"$p" && p="" || p="a changelog without a ## 0.10.0 heading passed, or the message does not name 0.10.0: '$p'"
expect "TC-029 the folder rules check fails, naming 0.10.0, when the changelog has no ## 0.10.0 section" "$p"
rm -rf "$tmp"

p=""
section=$(changelog_section CHANGELOG.md 0.11.0)
[ -n "$section" ] || p+="CHANGELOG.md has no ## 0.11.0 section"$'\n'
p+=$(grep -i 'folder command rule' <<<"$section" | sed 's/^/the 0.11.0 section still mentions folder command rules: /')
expect "TC-030 the 0.11.0 section of CHANGELOG.md carries no folder command rules line" "$p"

# The monorepo guide says when a component's project_setup runs (#76, FR-SETUP-009). The catalogue of #76 numbers
# its cases TC-024 to TC-031, already used above: here they are TC-032 to TC-039, each name giving the catalogue ID.
# The behaviour the guide describes is proved by the cases TC-001 to TC-019 of #67 (tests/setup.test.sh), not repeated here.
guide=docs/MONOREPOS.md
per_line=$(grep -F -e '**Per component**' "$guide" | grep -F -e '`project_setup`')
after_per=$(grep -F -A1 -e '**Per component**' "$guide" | sed -n 2p)
bullet=$(grep -E '^[[:space:]]*- \*\*`project_setup` runs for every component' "$guide")
step6=$(grep -F -e 'Check the runner has every toolchain' "$guide")
lacks() { # lacks <text> <what> <phrase>...: one problem line per phrase missing from text
  local text=$1 what=$2 phrase
  shift 2
  for phrase in "$@"; do grep -qF -e "$phrase" <<<"$text" || printf '%s does not contain "%s"\n' "$what" "$phrase"; done
}

p=""
[ -n "$per_line" ] || p+="$guide has no \"**Per component**\" line naming \`project_setup\`"$'\n'
[ -n "$step6" ] || p+="$guide has no step \"Check the runner has every toolchain\""$'\n'
p+=$(
  lacks "$after_per" 'the line after "**Per component**" (the component function list)' 'factory setup'
  lacks "$step6" 'the toolchain step' 'factory setup'
)
expect "TC-032 (#76 TC-024) the component function list and the toolchain step both say factory setup runs project_setup" "$p"

p=""
[ -n "$bullet" ] || p+="$guide has no bullet starting \"\`project_setup\` runs for every component\""$'\n'
p+=$(lacks "$bullet" 'the project_setup bullet' 'factory setup' 'Prepare' 'project_setup' 'order of `FACTORY_COMPONENTS`' 'its own component')
expect "TC-033 (#76 TC-025) the project_setup bullet names factory setup, the Prepare step, declaration order and its own component" "$p"

p=""
grep -qE 'stops at the first one that fails|first failure' <<<"$bullet" ||
  p="the project_setup bullet does not say setup stops at the first one that fails: '$bullet'"
expect "TC-034 (#76 TC-026) the project_setup bullet says setup stops at the first failure" "$p"

p=$(lacks "$per_line" 'the "**Per component**" line' 'top-level' '`project_setup`' 'ignored')
expect "TC-035 (#76 TC-027) the component function list says a top-level project_setup is ignored" "$p"

p=""
grep -F -e '.factory/local/gates.sh' "$guide" | grep -F -e 'remove' | grep -qF -e 'twice' ||
  p="no line of $guide tells to remove the .factory/local/gates.sh workaround because setup would run twice"
expect "TC-036 (#76 TC-028) the guide tells to remove the gates.sh workaround, which would run setup twice" "$p"

p=$(lacks "$step6" 'the toolchain step' '`project_setup`' '`factory setup` runs for every component')
grep -qF -e 'which runs' <<<"$step6" && ! grep -qF -e 'every component' <<<"$step6" &&
  p+="the toolchain step keeps the old wording 'which runs' without 'every component'"$'\n'
expect "TC-037 (#76 TC-029) the toolchain step says factory setup runs project_setup for every component" "$p"

p=""
[ -z "$tc022" ] || p+="TC-022 failed on the monorepo guide or example"$'\n'
[ -z "$tc023" ] || p+="TC-023 failed: a folder command rule is shown"$'\n'
for link in $(grep -oE '\]\([^): ]+\)' "$guide" | sed 's/^](//; s/)$//; s/#.*//'); do
  [ -z "$link" ] || [ -e "$(dirname "$guide")/$link" ] || p+="$guide: dead relative link $link"$'\n'
done
expect "TC-038 (#76 TC-030) the other monorepo guide checks still pass and the guide has no dead relative link" "$p"

spec=docs/specifications/setup/functional.md
p=""
grep -E '^- \*\*FR-SETUP-002\*\*' "$spec" | grep -qF -e 'order of `FACTORY_COMPONENTS`' ||
  p+="$spec has no FR-SETUP-002 on the order of FACTORY_COMPONENTS"$'\n'
grep -E '^- \*\*FR-SETUP-007\*\*' "$spec" | grep -qF -e 'stops there' ||
  p+="$spec has no FR-SETUP-007 on stopping at the failed component"$'\n'
awk '/^## / {on = ($0 == "## Exclusions")} on' "$spec" | grep -F -e 'outside every component function' | grep -qF -e 'ignored' ||
  p+="$spec has no Exclusions line saying a top-level project_setup stays ignored"$'\n'
expect "TC-039 (#76 TC-031) the setup specification states what the guide says: order, stop at first failure, top-level ignored" "$p"

# The release notes of #76 (technical specification, issue #76): the release that brought it (0.11.2) notes the guide's
# new wording. Its own section, not the topmost one, so that later releases (#90) do not break the check.
p=""
top=$(changelog_section CHANGELOG.md 0.11.2)
grep -F -e 'MONOREPOS.md' <<<"$top" | grep -qF -e 'factory setup' ||
  p="the 0.11.2 section of CHANGELOG.md has no line saying MONOREPOS.md now tells that factory setup runs every component's project_setup"
expect "#76 the 0.11.2 CHANGELOG.md section notes the monorepo guide's factory setup wording" "$p"

# The before hook is no part of a stage's duration (#140, FR-RUNSUMMARY-013). The changelog entry is found by what it
# says, in any section, so that later releases do not break the check.
p=""
definition=$(grep -oE "A stage's duration is[^.]*\." core/docs/WORKFLOW.md | head -1)
[ -n "$definition" ] || p+="core/docs/WORKFLOW.md has no sentence \"A stage's duration is ...\""$'\n'
grep -qiE 'hook' <<<"$definition" && grep -qiE 'before' <<<"$definition" && grep -qiE 'after' <<<"$definition" ||
  p+="WORKFLOW.md's duration definition does not say that the hooks before and after a stage are excluded: '$definition'"$'\n'
grep -iE 'before hook|hook_before' CHANGELOG.md | grep -qi 'duration' ||
  p+="CHANGELOG.md has no entry naming the before hook and the stage duration"$'\n'
expect "TC-007 (#140) WORKFLOW.md excludes the hooks before and after a stage from its duration; CHANGELOG.md has the entry" "$p"

echo "evaluation fixtures (no agent)"
out=$(evals/run.sh --setup-only 2>&1); rc=$?
expect "every scenario's fixture builds" "$( [ $rc = 0 ] || grep -E '^  (fail|infra)' <<<"$out")"

# The run of this file as a whole (#115): TC-026 reported ok and nothing failed, so the file exits 0.
p=""
[ -z "$tc026" ] || p+="TC-026 did not pass"$'\n'
[ "$FAILS" -eq 0 ] || p+="$FAILS check(s) of tests/static.test.sh failed"$'\n'
expect "TC-031 tests/static.test.sh passes as a whole, TC-026 included" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
