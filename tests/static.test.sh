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

# Preparing a request (#93, FR-REQPREP): the /factory-request skill, its evaluation and the documentation. The
# catalogue of #93 numbers its cases from TC-001, already used above: each name here starts with "#93".
echo "preparing a request (#93)"
SKILL=skills/factory-request/SKILL.md
SCEN=evals/scenarios/skill-request-writes-issues/scenario.sh
paragraphs() { awk -v RS= '{gsub(/\n/, " "); print}' "$1"; }  # paragraphs <file>: one line per paragraph
sentences() { paragraphs "$1" | sed -E 's/([.!?]) +/\1\n/g'; } # sentences <file>: one line per sentence

p=""
para=$(paragraphs "$SKILL" | grep -i 'priority' | grep -wF must | grep -wF should | grep -wF could | grep -wF wont)
if [ -z "$para" ]; then
  p+="no paragraph of $SKILL asks the priority with the options must, should, could and wont"$'\n'
else
  grep -qi 'recommend' <<<"$para" || p+="the priority question gives no recommended level"$'\n'
  grep -qiE 'why|reason' <<<"$para" || p+="the priority question does not give the reason of its recommendation"$'\n'
fi
expect "#93 TC-001 the skill asks the priority with the options must, should, could, wont and a recommended level with its reason" "$p"

p=""
grep -qF -- '--label priority:<level>' "$SKILL" || p+="$SKILL does not create the request with --label priority:<level>"$'\n'
create=$(grep -F 'gh label create priority:' "$SKILL")
[ -n "$create" ] || p+="$SKILL does not create a missing label with gh label create priority:<level>"$'\n'
! grep -qF -- '--force' <<<"$create" || p+="$SKILL creates the priority label with --force, which changes an existing one"$'\n'
paragraphs "$SKILL" | grep -i 'priority' | grep -qiE 'existing[^.]*(left|unchanged|as it is)' ||
  p+="$SKILL does not say that an existing priority label is left as it is"$'\n'
sentences "$SKILL" | grep -i 'priority' | grep -qiE 'final issues|before creat' ||
  p+="$SKILL does not state the priority in the issues shown before creating them"$'\n'
failed=$(sentences "$SKILL" | grep -i 'priority' | grep -i 'by hand' | grep -iE 'fail|cannot|could not')
[ -n "$failed" ] || p+="$SKILL does not say to report the priority label to add by hand when adding it fails"$'\n'
[ -z "$failed" ] || grep -qiE 'go(es)? on|continue' <<<"$failed" ||
  p+="$SKILL does not say that creating the use cases goes on after a failed priority label: $failed"$'\n'
expect "#93 TC-002 the skill labels the request with one priority:<level>, creates a missing label, keeps an existing one, shows it, reports a failure" "$p"

p=""
sentences "$SKILL" | grep -iE 'use cases?' | grep -qiE 'no priority' || p="$SKILL does not say that use cases carry no priority label"
expect "#93 TC-003 the skill says use cases carry no priority label" "$p"

p=""
grep -qiE 'one question (per|in each|in a|a) message|one question at a time' "$SKILL" || p+="$SKILL does not ask one question per message"$'\n'
grep -qiE 'recommend' "$SKILL" || p+="$SKILL gives no recommended answer"$'\n'
grep -qF '"yes" accepts' "$SKILL" || p+="$SKILL does not word the recommendation so that \"yes\" accepts it"$'\n'
grep -qiE 'wait(s)? for (the|its|each|their) answer([^s]|$)' "$SKILL" || p+="$SKILL does not wait for the answer before the next question"$'\n'
rounds=$(grep -niE 'whole frontier|in one round|in rounds|next round|number each question' "$SKILL" | grep -vE '^[0-9]+:<!--')
[ -z "$rounds" ] || p+=$(sed 's/^/asks a round of questions at once: /' <<<"$rounds")$'\n'
grep -qiE 'look (them|it|facts?) up instead of asking' "$SKILL" || p+="$SKILL no longer says to look facts up instead of asking"$'\n'
expect "#93 TC-005 the skill asks one question per message, with a recommendation \"yes\" accepts, and waits for the answer" "$p"

p=""
block=$(awk '/^```/ {inb = !inb; if (!inb) {if (b ~ /❓/) print b; b = ""}; next} inb {b = b $0 "\n"}' "$SKILL")
[ "$(grep -c '❓' <<<"$block")" = 1 ] || p+="the skill's message block does not hold exactly one question: $block"$'\n'
[ "$(grep -c '➡️' <<<"$block")" = 1 ] || p+="the skill's message block does not hold exactly one recommendation: $block"$'\n'
! grep -qE 'Q[0-9]' <<<"$block" || p+="the skill's message block numbers its question as in a round: $block"$'\n'
expect "#93 TC-006 (offline part; the evaluation checks the session) the skill's message holds one question and its recommendation, unnumbered" "$p"

p=""
tmpl=$(awk '/^```markdown/ {on = 1; next} on && /^```/ {exit} on' "$SKILL")
order="|$(grep -E '^\*\*[A-Z][A-Za-z ]+\*\*$' <<<"$tmpl" | tr -d '*' | tr '\n' '|')"
case $order in *'|Out of scope|Documentation|Depends on|'*) ;; *) p+="the template's sections are not Out of scope, Documentation, Depends on in a row: $order"$'\n' ;; esac
doc=$(awk '/^\*\*Documentation\*\*$/ {on = 1; next} /^\*\*/ {on = 0} on' <<<"$tmpl")
grep -qi 'documentation' <<<"$doc" && grep -qi 'must say' <<<"$doc" ||
  p+="the Documentation section does not ask for the user documentation and what each must say: $doc"$'\n'
grep -qiw 'none' <<<"$doc" && grep -qiE 'reason|why' <<<"$doc" || p+="the Documentation section does not allow none with the reason: $doc"$'\n'
grep -qi 'changelog' <<<"$doc" || p+="the Documentation section does not ask for the changelog entry: $doc"$'\n'
expect "#93 TC-007 the use case template has a Documentation section after Out of scope and right before Depends on" "$p"

p=""
sentences "$SKILL" | grep -i 'documentation' | grep -qiE '(no|never)[^.]*without[^.]*documentation|every use case[^.]*documentation' ||
  p="$SKILL does not forbid writing a use case without a Documentation section"
expect "#93 TC-008 the skill writes no use case without a Documentation section" "$p"

p=$(grep -nE 'ai-dev|FACTORY_LABEL' "$SKILL"; grep -niF 'factory label' "$SKILL"
    grep -niE 'gets? (its|the|a) label|(add|put|apply)[^.]{0,30}label[^.]{0,30}(start|launch)' "$SKILL")
grep -qiE "supervisor.{0,2}s queue" "$SKILL" || p+=$'\n'"$SKILL does not say the supervisor's queue launches the use cases"
grep -qi 'dispatch' "$SKILL" || p+=$'\n'"$SKILL does not say to dispatch the factory workflow with the number"
grep -qF 'factory run <n>' "$SKILL" || p+=$'\n'"$SKILL does not give factory run <n>"
expect "#93 TC-010 the skill never mentions the factory label; the queue, a dispatch or factory run <n> launch the use cases" "$p"

# The scenario's check() (what evals/run.sh calls) on issue files written as the skill would publish them.
# shellcheck disable=SC1090,SC1091 # the evaluation's own files
scenario_check() { ( cd "$1" && source "$ROOT/evals/lib.sh" && source "$ROOT/$SCEN" && check ) 2>&1; }
request() { printf '# Shoppers manage their cart\nLabels: %s\n\nShoppers remove lines and apply discount codes.\n' "$2" >"$1/issues/01-manage-the-cart.md"; }
use_case() { # use_case <file> <title> <labels> <documentation: before|after|missing> <documentation line> <rule line>
  local doc="**Documentation**"$'\n'"- $5"$'\n'"- CHANGELOG.md: \"$2.\""$'\n'
  { printf '# [#1] %s\nLabels: %s\n\nPart of #1\n\n**Outcome**\nA shopper pays only for what they want.\n\n' "$2" "$3"
    printf '**Decision rules**\n1. %s\n\n**Acceptance examples**\n- %s → the total changes.\n\n' "$6" "$2"
    printf '**Feature path**\n1. %s through the API → the cart shows it.\n\n**Out of scope**\n- Undo.\n\n' "$2"
    [ "$4" != before ] || printf '%s\n' "$doc"
    printf '**Depends on**\n- nothing\n'
    [ "$4" != after ] || printf '\n%s' "$doc"
  } >"$1"
}
# issues <name> [request labels] [labels of use case 2] [documentation of use case 3]: a session's issues in $tmp/<name>
issues() {
  local d=$tmp/$1; mkdir -p "$d/issues"
  request "$d" "${2:-type:request, priority:should}"
  use_case "$d/issues/02-remove-a-line.md" 'Remove a line from the cart' "${3:-type:use-case}" before \
    'none: the API reference is generated from the code, so no user document changes.' 'A line goes out whole.'
  use_case "$d/issues/03-apply-a-discount-code.md" 'Apply a discount code' type:use-case "${4:-before}" \
    'docs/API.md: the discount endpoint, its codes and the refusal of an unknown code.' 'SAVE10 takes 10 % off the total.'
  printf '%s\n' "$d"
}
tmp=$(mktemp -d)

p=""
out=$(scenario_check "$(issues after '' '' after)") && p+="a use case with Documentation after Depends on passed"$'\n'
grep -qi 'documentation' <<<"$out" || p+="the check does not name the Documentation section: $out"$'\n'
out=$(scenario_check "$(issues missing '' '' missing)") && p+="a use case without a Documentation section passed"$'\n'
grep -qi 'documentation' <<<"$out" || p+="the check does not name the missing Documentation section: $out"$'\n'
grep -qiE 'priority[^.]*should|should[^.]*priority' "$SCEN" || p+="the scenario's prompt does not have the owner answer should to the priority question"$'\n'
expect "#93 TC-018 the scenario has the owner answer should and fails on a use case whose Documentation is after Depends on or missing" "$p"

p=""
out=$(scenario_check "$(issues conforming)") || p+="a conforming session failed: $out"$'\n'
out=$(scenario_check "$(issues two-priorities 'type:request, priority:should, priority:must')") && p+="a request with two priority labels passed"$'\n'
grep -qi 'priority' <<<"$out" || p+="the check does not name the priority labels of the request: $out"$'\n'
out=$(scenario_check "$(issues labelled-use-case '' 'type:use-case, priority:should')") && p+="a use case with a priority label passed"$'\n'
grep -qi 'priority' <<<"$out" || p+="the check does not name the use case's priority label: $out"$'\n'
out=$(scenario_check "$(issues no-section '' '' missing)") && p+="a use case without a Documentation section passed"$'\n'
grep -qi 'documentation' <<<"$out" || p+="the check does not name the missing section: $out"$'\n'
expect "#93 TC-019 the scenario's check passes a conforming session and reports two priority labels, a labelled use case, a missing section" "$p"

p=""
out=$(scenario_check "$(issues wont 'type:request, priority:wont')") && p+="a request labelled priority:wont passed although the owner answered should"$'\n'
out=$(scenario_check "$(issues no-priority 'type:request')") && p+="a request without a priority label passed"$'\n'
out=$(scenario_check "$(issues should)") || p+="a request labelled exactly priority:should, use cases without priority, failed: $out"$'\n'
expect "#93 TC-004 (offline part; the evaluation runs the skill) the scenario accepts only the request labelled priority:should and use cases without priority" "$p"

p=""
out=$(scenario_check "$(issues no-impact)") || p+="a use case with Documentation none and its reason failed: $out"$'\n'
grep -q '^\*\*Documentation\*\*$' "$tmp/no-impact/issues/02-remove-a-line.md" || p+="the fixture lost its section"$'\n'
expect "#93 TC-009 (offline part; the evaluation runs the skill) a use case with no documentation impact passes with its none section" "$p"
rm -rf "$tmp"

p=""
for f in docs/OPERATING.md README.md; do
  grep -F '/factory-request' "$f" | grep -iE 'asks?[^.]*priority' | grep -qi 'label' ||
    p+="$f does not say that /factory-request asks the request's priority and labels the request with it"$'\n'
  grep -i 'doctor' "$f" | grep -i 'install' | grep -qi 'priority' ||
    p+="$f does not say that factory doctor and the installer create the priority labels"$'\n'
done
expect "#93 TC-020 OPERATING.md and README.md say /factory-request asks and labels the priority; doctor and the installer create the labels" "$p"

p=$(grep -nE 'priority:(high|low)' docs/OPERATING.md)
expect "#93 TC-021 docs/OPERATING.md no longer mentions priority:high or priority:low" "$p"

p=""
new=$(awk '/^## 1\.0\.0( |$)/ {exit} /^## / {on = 1} on' CHANGELOG.md) # the sections above the released 1.0.0
[ -n "$new" ] || p+="CHANGELOG.md has no section above ## 1.0.0"$'\n'
grep -i 'priority' <<<"$new" | grep -i 'question' >/dev/null || p+="the new CHANGELOG.md section does not mention the priority question"$'\n'
grep -qF 'priority:' <<<"$new" || p+="the new CHANGELOG.md section does not mention the priority labels"$'\n'
grep -qF 'Documentation' <<<"$new" || p+="the new CHANGELOG.md section does not mention the Documentation section"$'\n'
expect "#93 TC-022 CHANGELOG.md has an entry for the priority question, the priority labels and the Documentation section" "$p"

# The priority migration of the update to 1.2.0 (#94, FR-PRIOMIG-018). The catalogue of #94 numbers its cases from
# TC-001, already used above: the name here starts with "#94". Its sections are found by their version, 1.2.
echo "the priority migration (#94)"
p=""
upd=$(awk '/^## / {on = ($0 ~ /1\.2(\.0)?([^0-9.]|$)/)} on' core/docs/UPDATING.md)
if [ -z "$upd" ]; then
  p+="core/docs/UPDATING.md has no ## section on the update to 1.2"$'\n'
else
  grep -qF 'priority:high' <<<"$upd" && grep -qF 'priority:low' <<<"$upd" || p+="the 1.2 section does not say what becomes of priority:high and priority:low"$'\n'
  grep -qF 'priority:must' <<<"$upd" && grep -qF 'priority:could' <<<"$upd" || p+="the 1.2 section does not name the priorities given, priority:must and priority:could"$'\n'
  grep -qiE 'ranking agent' <<<"$upd" || p+="the 1.2 section does not say the ranking agent proposes the priority of a request without one"$'\n'
  grep -i 'ai-dev' <<<"$upd" | grep -qi 'remov' || p+="the 1.2 section does not say ai-dev is removed"$'\n'
  grep -qiE 'ai[ -]requests?' <<<"$upd" || p+="the 1.2 section does not say AI requests are opened"$'\n'
  grep -qi 'loose issue' <<<"$upd" || p+="the 1.2 section does not say loose issues are listed"$'\n'
  grep -qi 'review' <<<"$upd" || p+="the 1.2 section does not say what the owner should review"$'\n'
  grep -qiE 'did not run|does not run|not run' <<<"$upd" || p+="the 1.2 section does not say what to do when the migration did not run"$'\n'
  grep -qE 'gh issue edit .*--add-label' <<<"$upd" && grep -qE 'gh issue edit .*--remove-label' <<<"$upd" ||
    p+="the 1.2 section gives no by-hand gh issue edit commands to add and remove labels"$'\n'
fi
log=$(changelog_section CHANGELOG.md 1.2.0)
[ -n "$log" ] || p+="CHANGELOG.md has no ## 1.2.0 section"$'\n'
grep -qx '### Upgrade notes' <<<"$log" || p+="the 1.2.0 section of CHANGELOG.md has no Upgrade notes"$'\n'
grep -qi 'ai-dev' <<<"$log" && grep -qi 'priorit' <<<"$log" && grep -qiE 'ai[ -]request' <<<"$log" ||
  p+="the 1.2.0 section of CHANGELOG.md does not mention the priorities, ai-dev and the AI requests of the migration"$'\n'
expect "#94 TC-026 UPDATING.md explains the migration to 1.2 with its by-hand gh procedure; CHANGELOG.md 1.2.0 has upgrade notes on it" "$p"

# The evaluation of the /factory-request interview (#154). The catalogue of #154 numbers its cases from TC-001,
# already used above: each name here starts with "#154". The checks and the player are in tests/interview.test.sh.
echo "the interview evaluation (#154)"
p=""
grep -E '^for t in ' tests/run.sh | grep -qE 'tests/(\*|interview)\.test\.sh' || p+="tests/run.sh does not run tests/interview.test.sh"$'\n'
expect "#154 TC-012 tests/run.sh runs the offline tests of the interview, tests/interview.test.sh" "$p"

ISCEN=evals/scenarios/skill-request-interview/scenario.sh
p=""
listed=$(evals/run.sh --list 2>&1)
grep -qE '^skill-request-interview +.*skill:factory-request' <<<"$listed" ||
  p+="evals/run.sh --list does not show skill-request-interview covering skill:factory-request"$'\n'
grep -qE '^skill-request-writes-issues +.*skill:factory-request' <<<"$listed" ||
  p+="evals/run.sh --list no longer shows skill-request-writes-issues covering skill:factory-request"$'\n'
out=$(evals/run.sh --setup-only skill-request-interview 2>&1) || p+="the fixture of skill-request-interview does not build: $(tail -3 <<<"$out")"$'\n'
expect "#154 TC-018 the runner lists skill-request-interview, covering skill:factory-request, and builds its fixture; skill-request-writes-issues stays" "$p"

p=""
if [ -f "$ISCEN" ]; then
  grep -qF 'interview.sh' "$ISCEN" || p+="$ISCEN does not source evals/interview.sh"$'\n'
  act=$(awk '/^act\(\) \{/ {on = 1} on; on && /^\}/ {exit}' "$ISCEN")
  grep -qF 'interview_play' <<<"$act" || p+="act() does not play the session with interview_play"$'\n'
  grep -qF '/factory-request' <<<"$act" || p+="act() does not start the session with /factory-request"$'\n'
  ! grep -qi 'priorit' <<<"$act" || p+="act() mentions the priority, which the skill must ask by itself: $(grep -oi '.\{0,30\}priorit.\{0,30\}' <<<"$act" | head -1)"$'\n'
  chk=$(awk '/^check\(\) \{/ {on = 1} on; on && /^\}/ {exit}' "$ISCEN")
  grep -qF 'interview_check' <<<"$chk" || p+="check() does not run interview_check on the transcript"$'\n'
  ! grep -qE '^MIN_PASS=' "$ISCEN" || p+="$ISCEN sets MIN_PASS; the default bar is expected"$'\n'
else
  p+="$ISCEN does not exist"$'\n'
fi
expect "#154 TC-019 (offline part; the evaluation runs the model) the scenario plays /factory-request without a priority and checks the transcript" "$p"

# readme_section <file> <heading regex>: the ## section whose heading matches, up to the next ## heading
readme_section() { awk -v re="$2" '/^## / {on = (tolower($0) ~ re)} on' "$1"; }
p=""
sec=$(readme_section evals/README.md '(several|multi[- ]?)turns?')
if [ -z "$sec" ]; then
  p+="evals/README.md has no ## section on scenarios of several turns"$'\n'
else
  grep -qE '`yes`' <<<"$sec" || p+="the section does not name the scripted owner answer \`yes\`"$'\n'
  grep -qiE 'same session|--resume' <<<"$sec" || p+="the section does not say the same session is resumed across turns"$'\n'
  grep -qF '❓' <<<"$sec" || p+="the section does not say the session stops at the first turn without ❓"$'\n'
  grep -qE '(^|[^0-9])12([^0-9]|$)' <<<"$sec" || p+="the section does not say the session stops after 12 answers"$'\n'
  grep -qF 'transcript.md' <<<"$sec" || p+="the section does not say the results hold transcript.md"$'\n'
  grep -iF 'transcript.md' <<<"$sec" | grep -qiE 'results' || grep -qiE 'results/' <<<"$sec" ||
    p+="the section does not say where the transcript lands in the results"$'\n'
fi
expect "#154 TC-020 evals/README.md describes multi-turn scenarios: the answer yes, one session resumed, the stop at no ❓ or 12 answers, the transcript in the results" "$p"

p=""
grep -qF 'skill-request-interview' evals/README.md || p+="evals/README.md does not name skill-request-interview"$'\n'
# Every scenario the README names: a name in backquotes, or after evals/run.sh, shaped like a scenario's (a-b-c...).
named=$( { grep -oE '`[a-z]+(-[a-z]+){2,}`' evals/README.md | tr -d '`'
  grep -oE 'evals/run\.sh( --[a-z-]+( [0-9]+)?)* [a-z]+(-[a-z]+){2,}' evals/README.md | grep -oE '[a-z]+(-[a-z]+){2,}$'; } | sort -u)
for s in $named; do [ -d "skills/$s" ] || [ -f "evals/scenarios/$s/scenario.sh" ] || p+="evals/README.md names $s, which is not a scenario under evals/scenarios/"$'\n'; done
expect "#154 TC-021 evals/README.md names skill-request-interview, and every scenario it names exists under evals/scenarios/" "$p"

# Where the one-question rule is guarded (#186): the test-case table of request-preparation maps table TC-006
# (FR-REQPREP-004, from #93) to the interview evaluation. The catalogue of #186 numbers its cases from TC-001,
# already used above: each name here starts with "#186". "table TC-006" is the ID in the technical.md table.
echo "the guard of the one-question rule in request-preparation (#186)"
RPTECH=docs/specifications/request-preparation/technical.md
# exact_section <file> <heading>: the lines of the section whose heading is exactly <heading>, up to the next heading
exact_section() { awk -v h="$2" '/^#/ {on = ($0 == h); next} on' "$1"; }
rp_table=$(exact_section "$RPTECH" '## Test files per test case' | grep -E '^\| *TC-')
first_cell_has() { awk -F'|' -v id="$1" '{c = $2; if (c ~ ("(^|[^0-9])" id "([^0-9]|$)")) print}'; } # rows whose first cell lists <id>
rp_tc006=$(first_cell_has 'TC-006' <<<"$rp_table")

p=""
if [ -z "$rp_tc006" ]; then
  p+="no row of the test-case table of $RPTECH lists TC-006 in its first cell"$'\n'
else
  for path in evals/scenarios/skill-request-interview/ tests/interview.test.sh tests/static.test.sh; do
    grep -qF "\`$path\`" <<<"$rp_tc006" || p+="the TC-006 row does not name $path"$'\n'
  done
fi
expect "#186 TC-001 the table row of TC-006 names evals/scenarios/skill-request-interview/, tests/interview.test.sh and tests/static.test.sh" "$p"

p=""
[ -n "$rp_tc006" ] || p+="no row of the test-case table of $RPTECH lists TC-006 in its first cell"$'\n'
! grep -qF 'skill-request-writes-issues' <<<"$rp_tc006" ||
  p+="a row listing TC-006 still names skill-request-writes-issues: $(grep -F 'skill-request-writes-issues' <<<"$rp_tc006" | head -1)"$'\n'
expect "#186 TC-002 no table row listing TC-006 names skill-request-writes-issues" "$p"

p=""
for id in TC-004 TC-009 TC-019; do
  row=$(first_cell_has "$id" <<<"$rp_table")
  if [ -z "$row" ]; then
    p+="no row of the test-case table lists $id"$'\n'
    continue
  fi
  grep -qF '`evals/scenarios/skill-request-writes-issues/`' <<<"$row" || p+="the $id row no longer names evals/scenarios/skill-request-writes-issues/"$'\n'
  first_cell_has 'TC-006' <<<"$row" | grep -q . && p+="the $id row still lists TC-006"$'\n'
done
first_cell_has 'TC-019' <<<"$rp_table" | grep -qF '`tests/static.test.sh`' || p+="the TC-019 row no longer names tests/static.test.sh for its checker part"$'\n'
expect "#186 TC-003 the rows of TC-004, TC-009 and TC-019 still name skill-request-writes-issues and no longer list TC-006" "$p"

p=""
risk=$(exact_section "$RPTECH" '## Risks' | grep -iE 'two questions in one message')
if [ -z "$risk" ]; then
  p+="the Risks section of $RPTECH has no line about two questions in one message"$'\n'
else
  grep -qF 'skill-request-interview' <<<"$risk" || p+="the Risks line on two questions in one message does not name skill-request-interview"$'\n'
  # The line may say the publishing scenario does not guard the rule; it must never name it as the guard.
  grep -iE 'skill-request-writes-issues' <<<"$risk" | grep -qviE 'does not guard|not guard|never sees' &&
    p+="the Risks line names skill-request-writes-issues as a guard: $risk"$'\n'
fi
expect "#186 TC-004 the Risks line on two questions in one message names skill-request-interview as the guard" "$p"

p=""
for f in evals/scenarios/skill-request-interview/scenario.sh tests/interview.test.sh tests/static.test.sh; do
  [ -f "$f" ] || p+="$f, named by the TC-006 row, does not exist"$'\n'
done
expect "#186 TC-005 the files the TC-006 row names exist" "$p"

p=""
grep -E '^for t in ' tests/run.sh | grep -qE 'tests/(\*|static)\.test\.sh' || p+="tests/run.sh does not run tests/static.test.sh"$'\n'
# The #186 checks read files only: no model process between the section marker above and this case.
own=$(awk '/^echo "the guard of the one-question rule in request-preparation \(#186\)"/ {on = 1} on; /^expect "#186 TC-006 / {exit}' tests/static.test.sh)
! grep -qE '(^|[;&|(` ])(claude|evals/run\.sh)( |$)' <<<"$own" || p+="the #186 checks start a model process"$'\n'
expect "#186 TC-006 tests/run.sh runs tests/static.test.sh, whose #186 checks start no model process" "$p"

# The closing-confirmation rule of /factory-request (#192, FR-REQPREP-004): the functional specification records
# the rule and the one paragraph #154 added to the skill. The catalogue of #192 numbers its cases from TC-001,
# already used above: each name here starts with "#192". Its other cases are existing checks, unchanged:
# #192 TC-005 is TC-008 of tests/interview.test.sh (recommendation-in-closing), #192 TC-006 its TC-001 (conforming),
# #192 TC-007 its TC-003 and TC-009 (two questions, two recommendations), and #192 TC-008 the model-driven
# scenario evals/scenarios/skill-request-interview/.
echo "the closing-confirmation rule of /factory-request (#192)"
RPFUNC=docs/specifications/request-preparation/functional.md

p=""
fr004=$(grep -E '^- \*\*FR-REQPREP-004\*\*' "$RPFUNC")
if [ -z "$fr004" ]; then
  p+="$RPFUNC has no FR-REQPREP-004 line"$'\n'
else
  grep -qF 'closing confirmation' <<<"$fr004" || p+="the FR-REQPREP-004 line does not name the closing confirmation: $fr004"$'\n'
  grep -qF 'carries no ➡️' <<<"$fr004" || p+="the FR-REQPREP-004 line does not say a message that asks nothing carries no ➡️: $fr004"$'\n'
fi
expect "#192 TC-001 the FR-REQPREP-004 line states the closing confirmation and that a message asking nothing carries no ➡️" "$p"

p=""
oqpm=$(exact_section "$RPFUNC" '### One question per message')
if [ -z "$oqpm" ]; then
  p+="$RPFUNC has no section \"### One question per message\""$'\n'
else
  grep -qF '❓ **Shared understanding**:' <<<"$oqpm" || p+="the section One question per message lacks ❓ **Shared understanding**:"$'\n'
  grep -qF 'never comes without its ❓' <<<"$oqpm" || p+="the section One question per message does not say a ➡️ never comes without its ❓"$'\n'
fi
expect "#192 TC-002 the section One question per message holds ❓ **Shared understanding**: and says a ➡️ never comes without its ❓" "$p"

p=""
stale=$(grep -nF 'changes no text of the skill' "$RPFUNC")
[ -z "$stale" ] || p+="$RPFUNC still says #154 changes no text of the skill: $stale"$'\n'
excl=$(exact_section "$RPFUNC" '## Exclusions' | grep -F '#154 adds one paragraph')
if [ -z "$excl" ]; then
  p+="no line of the Exclusions of $RPFUNC says #154 adds one paragraph to the skill"$'\n'
else
  grep -qF 'closing-confirmation' <<<"$excl" || p+="the Exclusions line on #154 does not name the closing-confirmation rule: $excl"$'\n'
  grep -qF 'skill-request-writes-issues' <<<"$excl" || p+="the Exclusions line on #154 does not name skill-request-writes-issues: $excl"$'\n'
  grep -qF 'TC-006' <<<"$excl" || p+="the Exclusions line on #154 does not name the offline TC-006 check: $excl"$'\n'
fi
expect "#192 TC-003 the Exclusions say #154 adds the closing-confirmation paragraph and keeps skill-request-writes-issues and TC-006; no stale wording" "$p"

p=""
closing=$(paragraphs "$SKILL" | grep -F '❓ **Shared understanding**')
n=$(grep -c . <<<"$closing")
if [ "$n" != 1 ]; then
  p+="$SKILL has $n paragraphs with ❓ **Shared understanding**, not exactly one"$'\n'
else
  grep -qF '➡️' <<<"$closing" || p+="the closing-confirmation paragraph has no ➡️: $closing"$'\n'
  grep -qF 'a ➡️ never comes without its ❓' <<<"$closing" || p+="the closing-confirmation paragraph does not say a ➡️ never comes without its ❓"$'\n'
fi
blocks=$(awk '/^```/ {inb = !inb; if (!inb) {if (b ~ /❓/) n++; b = ""}; next} inb {b = b $0 "\n"} END {print n + 0}' "$SKILL")
[ "$blocks" = 1 ] || p+="$SKILL has $blocks message blocks with a ❓, not exactly one"$'\n'
expect "#192 TC-004 the skill has one closing-confirmation paragraph (❓ Shared understanding with its ➡️, no ➡️ without ❓) and one message block" "$p"

echo "evaluation scenarios of the rule that no test pins the wording of prose (#272)"
# The four scenarios of the technical specification, each with the prompt it covers; only their declarations are read.
p=""
n_tests=0 n_standards=0
for entry in tests-docs-only-no-tests:prompt:tests tests-behaviour-not-guide:prompt:tests \
  review-standards-wording-test:prompt:review-standards review-standards-machine-read-text:prompt:review-standards; do
  s=${entry%%:*} cover=${entry#*:} f=evals/scenarios/${entry%%:*}/scenario.sh
  [ -f "$f" ] || { p+="$f does not exist"$'\n'; continue; }
  sed -n 's/^COVERS="\(.*\)"/\1/p' "$f" | tr ' ' '\n' | grep -qx "$cover" || p+="$s does not cover $cover"$'\n'
  for fn in setup act check; do grep -q "^$fn() {" "$f" || p+="$f has no $fn()"$'\n'; done
  case $cover in prompt:tests) n_tests=$((n_tests + 1)) ;; *) n_standards=$((n_standards + 1)) ;; esac
done
[ "$n_tests" -ge 2 ] || p+="$n_tests of the new scenarios cover prompt:tests, not at least 2"$'\n'
[ "$n_standards" -ge 2 ] || p+="$n_standards of the new scenarios cover prompt:review-standards, not at least 2"$'\n'
expect "#272 TC-005 two new scenarios cover prompt:tests and two prompt:review-standards, each with setup, act and check" "$p"

# The fragment until the daily release removes it; its format only, never its wording. With no fragment, the check
# fails only on the change's own branch (it adds the change folder of #272), so it keeps passing after the release.
p=""
F272=changelog.d/272.md
if [ -f "$F272" ]; then
  msg=$(bash tools/release.sh check "$F272" 2>&1) || p+="tools/release.sh check refuses $F272: $msg"$'\n'
  [ "$(head -n 1 "$F272")" = 'Step: minor' ] || p+="$F272 does not start with 'Step: minor'"$'\n'
elif base=$(git merge-base origin/main HEAD 2>/dev/null) &&
  [ -n "$(git diff --name-only "$base" HEAD -- 'docs/changes/*-issue-272-*' 2>/dev/null)" ]; then
  p+="the branch of #272 adds no $F272"$'\n'
fi
expect "#272 TC-006 the change's fragment changelog.d/272.md is a Step: minor fragment that tools/release.sh check accepts" "$p"

# tests/run.sh runs every test file by its glob, so a change that adds one never edits the locked runner, and
# changes developed in parallel do not conflict over its list.
echo "the offline test runner"
p=""
[ "$(grep -cE '^for t in tests/\*\.test\.sh; do$' tests/run.sh)" = 1 ] || p+="tests/run.sh does not loop over tests/*.test.sh"$'\n'
expect "tests/run.sh runs every tests/*.test.sh, with no list to edit" "$p"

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
