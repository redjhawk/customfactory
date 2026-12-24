#!/usr/bin/env bash
# A factory update accepts only a release tag as its ref (#149). `factory update --ref` and the factory-update workflow
# accept a release tag vX.Y.Z or nothing (the latest release); the workflow passes its input and repository variables
# to its scripts as data, and only the repository owner runs it by hand.
# Offline: the real `factory` script of this checkout runs in throw-away projects against a fake release source (a
# release directory reached through file://, and stub gh and curl on PATH that log every call: the request log). The
# workflow's own run: blocks are taken from templates/github/workflows/factory-update.yml and run with `bash -e`, as
# GitHub runs them, with the step's env: values set in the environment.
set -uo pipefail
unset -v FACTORY_HOME FACTORY_REPO_URL GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
unset -v REF TAG BASE FACTORY_GIT_NAME FACTORY_GIT_EMAIL FACTORY_UPDATES GITHUB_OUTPUT RUNNER_TEMP FAKE_LATEST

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
FY=templates/github/workflows/factory.yml
G() { git -c user.name=t -c user.email=t@t "$@"; }

# ---- a reader of the workflow files ----
# wf.mjs <command> <file> ...: a small reader of the workflow YAML (keys, block scalars, steps) and an evaluator of
# GitHub expressions (literals, contexts, ! == != && || and format/contains). The context of an expression comes from
# the environment: CTX_EVENT, CTX_ACTOR, CTX_OWNER (github.*), VAR_<NAME> (vars.<NAME>, '' when unset),
# INPUT_<NAME> (inputs.<name>), OUT_<STEP>_<KEY> (steps.<step>.outputs.<key>).
#   scan            exit 1 and print each ${{ }} of inputs., github., vars. or steps. found in a run: block; exit 2
#                   when the file is missing or has no run: block
#   run <step>      the run: script of the step named <step>
#   env <step> <K>  the value of K in the step's env:
#   stepif <step>   "run" or "skip": the step's if: evaluated in the context
#   jobif <job>     the job's if: as written; with CTX_EVENT set, "run" or "skip"
#   render <step>   the step's run: script with every ${{ }} replaced by its value, as GitHub would write it
#   para <pat>...   exit 0 when one paragraph of the (Markdown) file matches every pattern (case-insensitive)
WF=$WORK/wf.mjs
cat >"$WF" <<'EOF'
import { readFileSync, existsSync } from 'node:fs';
const [cmd, file, ...args] = process.argv.slice(2);
if (!existsSync(file)) { console.log(`${file}: no such file`); process.exit(2); }
const text = readFileSync(file, 'utf8');
const lines = text.split('\n');
const E = process.env;

if (cmd === 'para') {
  const found = text.split(/\n[ \t]*\n/).some((p) => args.every((a) => new RegExp(a, 'i').test(p)));
  process.exit(found ? 0 : 1);
}

const ind = (l) => l.match(/^ */)[0].length;
const blank = (l) => /^\s*$/.test(l);
const comment = (l) => /^\s*#/.test(l);

function entry(i) {
  if (comment(lines[i])) return null;
  const m = lines[i].match(/^( *)(- +)?([A-Za-z_][\w.-]*):(?: +(.*))?$/);
  if (!m) return null;
  return { i, at: m[1].length + (m[2] ? m[2].length : 0), key: m[3], rest: (m[4] ?? '').trim(), dash: !!m[2] };
}
function value(e) {
  const r = e.rest;
  if (/^[|>][-+0-9]*( +#.*)?$/.test(r)) {
    const body = [];
    let j = e.i + 1;
    for (; j < lines.length; j++) { if (!blank(lines[j]) && ind(lines[j]) <= e.at) break; body.push(lines[j]); }
    while (body.length && blank(body[body.length - 1])) body.pop();
    const n = Math.min(...body.filter((l) => !blank(l)).map(ind));
    const t = body.map((l) => l.slice(Math.min(n, ind(l)))).join('\n');
    return { text: body.length ? t + '\n' : '', end: j, block: true };
  }
  if (r === '') return { text: '', end: e.i + 1, block: false };
  const parts = [r];
  let j = e.i + 1;
  for (; j < lines.length; j++) { if (blank(lines[j]) || comment(lines[j]) || ind(lines[j]) <= e.at) break; parts.push(lines[j].trim()); }
  let t = parts.join(' ');
  if (/^'.*'$/s.test(t)) t = t.slice(1, -1).replace(/''/g, "'");
  else if (/^".*"$/s.test(t)) t = JSON.parse(t);
  else t = t.replace(/ +#.*$/, '');
  return { text: t, end: j, block: false };
}
const entries = [];
for (let i = 0; i < lines.length;) {
  const e = entry(i);
  if (!e) { i++; continue; }
  const v = value(e);
  e.value = v.text; e.block = v.block;
  entries.push(e);
  i = v.end;
}
const endOf = (e, at) => { // the first line after e that is less indented than at
  let j = e.i + 1;
  for (; j < lines.length; j++) if (!blank(lines[j]) && !comment(lines[j]) && ind(lines[j]) < at) break;
  return j;
};
function step(name) {
  const s = entries.find((e) => e.key === 'name' && e.dash && e.value === name);
  if (!s) { console.error(`${file}: no step named ${name}`); process.exit(3); }
  const end = endOf(s, s.at);
  return { s, end, props: entries.filter((e) => e.i >= s.i && e.i < end && e.at === s.at) };
}
const prop = (st, key) => st.props.find((e) => e.key === key);
function job(name) {
  const j = entries.find((e) => e.key === name && e.at === 2);
  if (!j) { console.error(`${file}: no job ${name}`); process.exit(3); }
  const end = endOf(j, 3);
  return entries.filter((e) => e.i > j.i && e.i < end && e.at === 4);
}

function context() {
  const vars = {}, inputs = {}, steps = {};
  for (const [k, v] of Object.entries(E)) {
    if (k.startsWith('VAR_')) vars[k.slice(4)] = v;
    if (k.startsWith('INPUT_')) inputs[k.slice(6).toLowerCase()] = v;
    const m = k.match(/^OUT_([A-Z0-9]+)_(\w+)$/);
    if (m) { const s = m[1].toLowerCase(); (steps[s] ??= { outputs: {} }).outputs[m[2].toLowerCase()] = v; }
  }
  const actor = E.CTX_ACTOR ?? '';
  return {
    github: { event_name: E.CTX_EVENT ?? '', actor, triggering_actor: actor, repository_owner: E.CTX_OWNER ?? '' },
    vars: new Proxy(vars, { get: (o, k) => (k in o ? o[k] : '') }),
    inputs: new Proxy(inputs, { get: (o, k) => (k in o ? o[k] : '') }),
    steps: new Proxy(steps, { get: (o, k) => (k in o ? o[k] : { outputs: new Proxy({}, { get: () => '' }) }) }),
    secrets: new Proxy({}, { get: () => '' }),
  };
}
const truthy = (x) => !(x === null || x === undefined || x === false || x === '' || x === 0);
const str = (x) => (x === null || x === undefined ? '' : String(x));
const same = (a, b) => (typeof a === typeof b && typeof a !== 'string' ? a === b : str(a).toLowerCase() === str(b).toLowerCase());
function evaluate(source, ctx) {
  const src = source.trim().replace(/^\$\{\{([\s\S]*)\}\}$/, '$1').trim();
  const toks = [];
  const re = /\s*(?:('(?:[^']|'')*')|(\d+(?:\.\d+)?)|(&&|\|\||==|!=|[!(),.])|([A-Za-z_][\w-]*))/y;
  for (let k = 0; k < src.length;) {
    re.lastIndex = k;
    const m = re.exec(src);
    if (!m) throw new Error(`cannot read the expression at: ${src.slice(k)}`);
    k = re.lastIndex;
    if (m[1] !== undefined) toks.push({ t: 'str', v: m[1].slice(1, -1).replace(/''/g, "'") });
    else if (m[2] !== undefined) toks.push({ t: 'num', v: Number(m[2]) });
    else if (m[3] !== undefined) toks.push({ t: 'op', v: m[3] });
    else toks.push({ t: 'id', v: m[4] });
  }
  let p = 0;
  const isOp = (v) => toks[p] && toks[p].t === 'op' && toks[p].v === v;
  const eat = (v) => { if (!isOp(v)) throw new Error(`expected ${v} in: ${src}`); p++; };
  const or = () => { let a = and(); while (isOp('||')) { p++; const b = and(); a = truthy(a) ? a : b; } return a; };
  const and = () => { let a = cmp(); while (isOp('&&')) { p++; const b = cmp(); a = truthy(a) ? b : a; } return a; };
  const cmp = () => {
    let a = unary();
    while (isOp('==') || isOp('!=')) { const o = toks[p++].v; const b = unary(); a = o === '==' ? same(a, b) : !same(a, b); }
    return a;
  };
  const unary = () => { if (isOp('!')) { p++; return !truthy(unary()); } return primary(); };
  const call = (name, a) => {
    switch (name.toLowerCase()) {
      case 'format': return str(a[0]).replace(/\{(\d+)\}/g, (_, n) => str(a[Number(n) + 1]));
      case 'contains': return Array.isArray(a[0]) ? a[0].some((x) => same(x, a[1])) : str(a[0]).toLowerCase().includes(str(a[1]).toLowerCase());
      default: throw new Error(`the test's evaluator does not know the function ${name}`);
    }
  };
  const primary = () => {
    const t = toks[p++];
    if (!t) throw new Error(`unexpected end of: ${src}`);
    if (t.t === 'str' || t.t === 'num') return t.v;
    if (t.t === 'op' && t.v === '(') { const v = or(); eat(')'); return v; }
    if (t.t === 'id') {
      if (t.v === 'true') return true;
      if (t.v === 'false') return false;
      if (t.v === 'null') return null;
      if (isOp('(')) {
        p++;
        const a = [];
        if (!isOp(')')) { a.push(or()); while (isOp(',')) { p++; a.push(or()); } }
        eat(')');
        return call(t.v, a);
      }
      let v = ctx[t.v];
      while (isOp('.')) { p++; const n = toks[p++]; v = v === null || v === undefined ? null : v[n.v]; }
      return v === undefined ? null : v;
    }
    throw new Error(`unexpected ${t.v} in: ${src}`);
  };
  const v = or();
  if (p !== toks.length) throw new Error(`cannot read the end of: ${src}`);
  return v;
}

switch (cmd) {
  case 'scan': {
    const runs = entries.filter((e) => e.key === 'run');
    if (!runs.length) { console.log(`${file}: no run: block`); process.exit(2); }
    let bad = 0;
    for (const r of runs) {
      for (const m of r.value.matchAll(/\$\{\{([\s\S]*?)\}\}/g)) {
        if (/(^|[^\w.])(inputs|vars|steps|github)\s*\./.test(m[1])) { console.log(`${file}:${r.i + 1}: run: block holds ${m[0]}`); bad = 1; }
      }
    }
    process.exit(bad);
  }
  case 'run': { const v = prop(step(args[0]), 'run'); process.stdout.write(v ? v.value : ''); break; }
  case 'env': {
    const st = step(args[0]);
    const env = prop(st, 'env');
    if (!env) break;
    const end = endOf(env, env.at + 1);
    const kv = entries.find((e) => e.i > env.i && e.i < end && e.key === args[1]);
    process.stdout.write(kv ? kv.value : '');
    break;
  }
  case 'stepif': { const c = prop(step(args[0]), 'if'); console.log(!c || truthy(evaluate(c.value, context())) ? 'run' : 'skip'); break; }
  case 'jobif': {
    const c = job(args[0]).find((e) => e.key === 'if');
    if (E.CTX_EVENT === undefined) { process.stdout.write(c ? c.value : ''); break; }
    console.log(!c || truthy(evaluate(c.value, context())) ? 'run' : 'skip');
    break;
  }
  case 'render': {
    const r = prop(step(args[0]), 'run');
    const ctx = context();
    process.stdout.write((r ? r.value : '').replace(/\$\{\{([\s\S]*?)\}\}/g, (_, x) => str(evaluate(x, ctx))));
    break;
  }
  default: console.error(`unknown command ${cmd}`); process.exit(4);
}
EOF
wf() { node "$WF" "$@"; }
wf_ctx() { env -i PATH="$PATH" "$@"; } # wf_ctx [VAR=value...] node ...: an expression context with only these values

# ---- the fake release source ----
BIN=$WORK/bin
REQLOG=$WORK/requests
GHSTATE=$WORK/gh
SENT=$WORK/sentinel
mkdir -p "$BIN" "$GHSTATE"
: >"$WORK/gitconfig"
export REQLOG GHSTATE
# The fake GitHub: every call goes to the request log; the latest release is $FAKE_LATEST; an issue's body is kept in
# $GHSTATE/issue.md; after `pr create`, `pr list --state open` answers 12.
cat >"$BIN/gh" <<'EOF'
#!/usr/bin/env bash
printf 'gh %s\n' "$*" >>"$REQLOG"
body="" prev=""
for a in "$@"; do [ "$prev" != --body-file ] || body=$a; prev=$a; done
case "$1 $2" in
  "api "*/releases/latest) [ -n "${FAKE_LATEST:-}" ] || exit 1; echo "$FAKE_LATEST" ;;
  "issue create") cp "$body" "$GHSTATE/issue.md"; echo "https://github.com/o/r/issues/7" ;;
  "issue edit") cp "$body" "$GHSTATE/issue.md" ;;
  "pr create") touch "$GHSTATE/pr" ;;
  "pr list") case " $* " in *" --state open "*) [ ! -f "$GHSTATE/pr" ] || echo 12 ;; esac ;;
esac
exit 0
EOF
# The fake network: every call goes to the request log; file:// URLs (the release directory) are fetched, nothing else.
cat >"$BIN/curl" <<EOF
#!/usr/bin/env bash
printf 'curl %s\n' "\$*" >>"\$REQLOG"
case " \$* " in *" file://"*) exec "$(command -v curl)" "\$@" ;; esac
exit 6
EOF
chmod +x "$BIN/gh" "$BIN/curl"

# A release v0.8.2 in the release directory: its installer records that it ran.
REL=$WORK/rel
PKG=$WORK/pkg/agent-factory-v0.8.2
mkdir -p "$PKG" "$REL/releases/download/v0.8.2"
cat >"$PKG/install.sh" <<'EOF'
#!/usr/bin/env bash
# The installer of the fixture release v0.8.2.
set -e
while [ $# -gt 0 ]; do case $1 in --target) T=$2; shift ;; esac; shift; done
printf 'release 0.8.2\n' >"$T/.factory/release.txt"
sed -i 's/^# version .*/# version 0.8.2/' "$T/.factory/manifest.tsv"
echo "installed  .factory/release.txt"
EOF
chmod +x "$PKG/install.sh"
printf '# Changelog\n\n## 0.8.2 — 2026-01-01\n\n### Changes\n\n- The fixture release.\n' >"$PKG/CHANGELOG.md"
tar -czf "$REL/releases/download/v0.8.2/agent-factory-v0.8.2.tar.gz" -C "$WORK/pkg" agent-factory-v0.8.2
(cd "$REL/releases/download/v0.8.2" && sha256sum agent-factory-v0.8.2.tar.gz >SHA256SUMS)

project() { # project <dir> <version>: a repository with this checkout's factory installed, recorded at <version>
  local d=$1
  mkdir -p "$d/.factory"
  cp -r "$ROOT/core" "$d/.factory/core"
  printf '# version %s\n# repo file://%s\n' "$2" "$REL" >"$d/.factory/manifest.tsv"
  echo base >"$d/README.md"
  git -C "$d" init -q -b main && G -C "$d" add -A && G -C "$d" commit -q -m install
}
fu() { # fu <project> <args...>: `factory update <args>` in the project; stdout in $WORK/out, stderr in $WORK/err, status in RC
  local d=$1
  shift
  : >"$REQLOG"
  RC=0
  (cd "$d" && PATH="$BIN:$PATH" .factory/core/bin/factory update "$@") >"$WORK/out" 2>"$WORK/err" </dev/null || RC=$?
}
last_line() { tail -n 1 "$WORK/out"; }
refused() { # refused <value>: the last run failed with an error that names the value and the format vX.Y.Z
  local err
  err=$(cat "$WORK/err"; echo .)
  err=${err%.}
  [ "$RC" -ne 0 ] || printf 'exit 0 for --ref %q\n' "$1"
  [[ $err == *"$1"* ]] || printf 'the error does not name %q: %s\n' "$1" "$err"
  [[ $err == *vX.Y.Z* ]] || printf 'the error for %q does not give the format vX.Y.Z: %s\n' "$1" "$err"
}
untouched() { # untouched <project> <value>: nothing was requested from the release source and no file changed
  [ ! -s "$REQLOG" ] || printf 'requests for --ref %q: %s\n' "$2" "$(tr '\n' ';' <"$REQLOG")"
  local st
  st=$(git -C "$1" status --porcelain --untracked-files=all)
  [ -z "$st" ] || printf 'files changed for --ref %q: %s\n' "$2" "$st"
}
no_sentinel() { [ ! -e "$SENT" ] || printf 'the command in %q ran (%s exists)\n' "$1" "$SENT"; }

MALFORMED=('v1.2' '1.2.3' 'v1.2.3-rc1' 'v1.2.3 ' ' v1.2.3' 'v1.2.3.4' 'V1.2.3' 'v1.2.x' 'v1..3' $'v1.2.3\n')
HOSTILE=("v1.2.3; touch $SENT" "\$(touch $SENT)" "\`touch $SENT\`" "v1.2.3' && touch $SENT '" "v1.2.3|touch $SENT")

P081=$WORK/p081
P082=$WORK/p082
project "$P081" 0.8.1 >/dev/null
project "$P082" 0.8.2 >/dev/null
export FAKE_LATEST=v1.2.3

# ---- the command line ----
echo "factory update --ref takes a release tag"
fu "$P081" --check --ref v0.8.2
p=""
[ "$RC" = 0 ] || p+="exit $RC: $(cat "$WORK/err")"$'\n'
[ "$(last_line)" = "available v0.8.2" ] || p+="last line: $(last_line)"$'\n'
expect "TC-001 factory update --check --ref v0.8.2 on a project at 0.8.1 says: available v0.8.2" "$p"

fu "$P081" --check --ref v12.0.10
p=""
[ "$RC" = 0 ] || p+="exit $RC: $(cat "$WORK/err")"$'\n'
[ "$(last_line)" = "available v12.0.10" ] || p+="last line: $(last_line)"$'\n'
expect "TC-001 a tag with multi-digit groups is accepted: --check --ref v12.0.10 says available v12.0.10" "$p"

# The state line keeps today's wording ("as today", FR-UPDATEREF-001): up-to-date <tag>.
fu "$P082" --check --ref v0.8.2
p=""
[ "$RC" = 0 ] || p+="exit $RC: $(cat "$WORK/err")"$'\n'
[ "$(last_line)" = "up-to-date v0.8.2" ] || p+="last line: $(last_line)"$'\n'
expect "TC-002 --check --ref v0.8.2 on a project already at 0.8.2 is accepted and says it is up to date" "$p"

fu "$P082" --check
p=""
[ "$RC" = 0 ] || p+="exit $RC: $(cat "$WORK/err")"$'\n'
[ "$(last_line)" = "available v1.2.3" ] || p+="last line: $(last_line)"$'\n'
expect "TC-003 factory update --check with no --ref checks the latest release: available v1.2.3" "$p"

P3=$WORK/p3
project "$P3" 0.8.1 >/dev/null
fu "$P3" --ref v0.8.2
p=""
[ "$RC" = 0 ] || p+="exit $RC: $(cat "$WORK/err")"$'\n'
grep -qx 'release 0.8.2' "$P3/.factory/release.txt" 2>/dev/null || p+="the installer of v0.8.2 did not run"$'\n'
grep -qx '# version 0.8.2' "$P3/.factory/manifest.tsv" || p+="the manifest does not record 0.8.2"$'\n'
expect "TC-003 factory update --ref v0.8.2 installs the release v0.8.2" "$p"

echo "factory update refuses any other ref"
p="" q=""
for v in "${MALFORMED[@]}"; do
  fu "$P081" --check --ref "$v"
  acc p refused "$v"
  acc q untouched "$P081" "$v"
done
expect "TC-004 --check --ref with v1.2, 1.2.3, v1.2.3-rc1, spaces, four groups, V1.2.3, v1.2.x, v1..3 or a newline fails, naming the value and vX.Y.Z" "$p"
expect "TC-004 a malformed --ref downloads nothing and changes no file" "$q"

p="" q=""
for v in "${HOSTILE[@]}"; do
  rm -f "$SENT"
  fu "$P081" --check --ref "$v"
  acc p refused "$v"
  acc q no_sentinel "$v"
done
expect "TC-005 --check --ref with ; \$( ) backticks quotes or | fails, naming the value and vX.Y.Z" "$p"
expect "TC-005 no command contained in a rejected --ref runs" "$q"

p="" q=""
for v in "${MALFORMED[@]}" "${HOSTILE[@]}"; do
  rm -f "$SENT" "$WORK/summary.md"
  fu "$P081" --ref "$v" --summary "$WORK/summary.md"
  acc p refused "$v"
  acc q untouched "$P081" "$v"
  acc q no_sentinel "$v"
  [ ! -e "$WORK/summary.md" ] || q+="a summary was written for --ref $(printf '%q' "$v")"$'\n'
done
expect "TC-006 factory update --ref <rejected> --summary fails, naming the value and vX.Y.Z" "$p"
expect "TC-006 factory update --ref <rejected> downloads nothing, changes no file or installed version and writes no summary" "$q"

fu "$P082" --check --ref ''
p=""
[ "$RC" = 0 ] || p+="exit $RC: $(cat "$WORK/err")"$'\n'
[ "$(last_line)" = "available v1.2.3" ] || p+="last line: $(last_line)"$'\n'
expect "TC-007 an explicit empty --ref '' means the latest release: available v1.2.3" "$p"

p=""
for args in "--check --ref" "--ref"; do
  rm -f "$WORK/summary.md"
  # shellcheck disable=SC2086 # the words of the arguments
  fu "$P081" $args
  [ "$RC" -ne 0 ] || p+="factory update $args succeeded"$'\n'
  grep -qF 'vX.Y.Z' "$WORK/err" || p+="factory update $args does not give the format vX.Y.Z: $(cat "$WORK/err")"$'\n'
  acc p untouched "$P081" "(none, $args)"
done
fu "$P081" --ref bad --summary "$WORK/summary.md"
acc p refused bad
acc p untouched "$P081" bad
[ ! -e "$WORK/summary.md" ] || p+="a summary was written for --ref bad --summary"$'\n'
expect "TC-008 --ref with no value, or a rejected --ref before other options, fails with the format, downloads and changes nothing" "$p"

# ---- the workflow file, read ----
echo "the workflow passes its input and variables as data"
p=""
o=$(wf scan "$UPD") || p+="$o"$'\n'
wf env "$UPD" Check REF | grep -qE '^\$\{\{ *inputs\.ref *\}\}$' || p+="the Check step has no env REF: \${{ inputs.ref }}"$'\n'
for k in FACTORY_GIT_NAME FACTORY_GIT_EMAIL FACTORY_UPDATES; do
  wf env "$UPD" Update "$k" | grep -qE "^\\\$\\{\\{ *vars\\.$k *\\}\\}\$" || p+="the Update step has no env $k: \${{ vars.$k }}"$'\n'
done
expect "TC-009 no run: block of factory-update.yml holds an input, variable, step output or github expression; Check and Update take them from env:" "$p"

# A clean workflow with every kind of run: block; each mutation puts one expression into a run: block.
cat >"$WORK/clean.yml" <<'EOF'
name: sample
on:
  workflow_dispatch:
    inputs:
      ref: {description: 'Release tag', required: false, default: ''}
jobs:
  update:
    if: vars.FACTORY_UPDATES != 'off'
    runs-on: ubuntu-latest
    steps:
      - name: Check
        env:
          REF: ${{ inputs.ref }}
        run: |
          echo "$REF"
          echo MARK
          echo done
      - name: Inline
        run: echo INLINE
EOF
mutate() { # mutate <name> <awk program>: a copy of the clean workflow changed by the program
  awk "$2" "$WORK/clean.yml" >"$WORK/$1.yml"
}
# The awk program that writes "echo $X" in place of the line's text "echo $M" (both from the environment).
# shellcheck disable=SC2016 # an awk program
SWAP='{ i = index($0, "echo " ENVIRON["M"]); if (i) $0 = substr($0, 1, i - 1) "echo " ENVIRON["X"] substr($0, i + 5 + length(ENVIRON["M"])); print }'
# shellcheck disable=SC2016 # the expressions are literal text
MUTATIONS=('${{ inputs.ref }}' '${{ github.event.inputs.ref }}' '${{ vars.FACTORY_UPDATES }}' "\${{ vars.FACTORY_GIT_NAME || 'x' }}"
  "\${{ inputs.ref && format('--ref {0}', inputs.ref) || '' }}" '${{inputs.ref}}')
p=""
n=0
for x in "${MUTATIONS[@]}"; do
  n=$((n + 1))
  X=$x M=MARK mutate "m$n" "$SWAP"
  o=$(wf scan "$WORK/m$n.yml") && p+="the check passes with $x in a run: | block"$'\n'
  grep -qF -- "$x" <<<"$o" || p+="the check does not name $x: $o"$'\n'
  X=$x M=INLINE mutate "i$n" "$SWAP"
  o=$(wf scan "$WORK/i$n.yml") && p+="the check passes with $x in an inline run:"$'\n'
  grep -qF -- "$x" <<<"$o" || p+="the check does not name $x in an inline run: $o"$'\n'
done
# shellcheck disable=SC2016
mutate split '{ if ($0 ~ /echo MARK/) { print "          echo ${{ inputs.ref &&"; print "            format('"'"'--ref {0}'"'"', inputs.ref) }}" } else print }'
wf scan "$WORK/split.yml" >/dev/null && p+="the check passes with an expression spread over two lines of a run: | block"$'\n'
expect "TC-010 the offline check fails, naming the expression, when a run: block holds an input or variable expression" "$p"

# The same expressions outside run: blocks: in env:, if:, with: values and in comments.
cat >"$WORK/outside.yml" <<'EOF'
name: sample
# ${{ inputs.ref }} in a comment
jobs:
  update:
    if: ${{ vars.FACTORY_UPDATES != 'off' && inputs.ref != 'x' }} # ${{ github.event.inputs.ref }}
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          ref: ${{ vars.FACTORY_BASE_BRANCH || 'main' }}
      # ${{ vars.FACTORY_GIT_NAME }} in a comment between steps
      - name: Check
        if: steps.check.outputs.state == 'available' && github.actor == github.repository_owner
        env:
          REF: ${{ inputs.ref }}
          NAME: ${{ vars.FACTORY_GIT_NAME || 'agent-factory' }}
          GH_TOKEN: ${{ secrets.FACTORY_TOKEN }}
        run: |
          echo "$REF $NAME"
        # ${{ inputs.ref && format('--ref {0}', inputs.ref) || '' }}
      - name: Inline
        run: echo "$REF"
EOF
o=$(wf scan "$WORK/outside.yml")
expect "TC-011 the offline check passes when the expressions are only in env:, if:, with: values and comments" "$([ -z "$o" ] || echo "$o")"

p=""
o=$(wf scan "$UPD") || p+="the delivered factory-update.yml fails the check: $o"$'\n'
printf 'name: x\njobs:\n  a:\n    steps:\n      - uses: actions/checkout@v7\n' >"$WORK/norun.yml"
wf scan "$WORK/norun.yml" >/dev/null && p+="the check passes a workflow with no run: block"$'\n'
wf scan "$WORK/missing.yml" >/dev/null && p+="the check passes a missing file"$'\n'
expect "TC-012 the offline check passes the delivered factory-update.yml (and refuses a missing file or one with no run: block)" "$p"

echo "only the owner runs the workflow by hand"
job_runs() { wf_ctx CTX_OWNER=acme "$@" node "$WF" jobif "$UPD" update 2>&1; } # job_runs [VAR=value...]: run or skip
p=""
r=$(job_runs CTX_EVENT=schedule CTX_ACTOR=last-editor)
[ "$r" = run ] || p+="the daily run (schedule) does not run: $r"$'\n'
r=$(job_runs CTX_EVENT=workflow_dispatch CTX_ACTOR=acme)
[ "$r" = run ] || p+="a manual run by the owner does not run: $r"$'\n'
r=$(job_runs CTX_EVENT=workflow_dispatch CTX_ACTOR=mallory)
[ "$r" = skip ] || p+="a manual run by another actor is not skipped: $r"$'\n'
r=$(job_runs CTX_EVENT=schedule CTX_ACTOR=acme VAR_FACTORY_UPDATES=off)
[ "$r" = skip ] || p+="the daily run with FACTORY_UPDATES=off is not skipped: $r"$'\n'
r=$(job_runs CTX_EVENT=workflow_dispatch CTX_ACTOR=acme VAR_FACTORY_UPDATES=off)
[ "$r" = skip ] || p+="a manual run by the owner with FACTORY_UPDATES=off is not skipped: $r"$'\n'
owner=$(wf jobif "$FY" factory | grep -oE 'github\.actor *== *github\.repository_owner' | head -1)
[ -n "$owner" ] || p+="factory.yml has no owner comparison to compare with"$'\n'
wf jobif "$UPD" update | tr -s ' \n' ' ' | grep -qF -- "$owner" || p+="the update job does not compare the actor with the owner as factory.yml does ($owner)"$'\n'
T=$(awk '/^on:/ {on = 1; next} on && /^[^ #]/ {exit} on' "$UPD")
grep -qF -- "- cron: '17 6 * * *'" <<<"$T" || p+="the daily schedule is not 17 6 * * *"$'\n'
grep -qE "^  workflow_dispatch:" <<<"$T" || p+="no workflow_dispatch trigger"$'\n'
grep -qE "^ +ref: .*default: ''" <<<"$T" || p+="the workflow_dispatch has no input ref with an empty default"$'\n'
expect "TC-016 the update job runs on the schedule and for the owner, skips another actor's manual run and FACTORY_UPDATES=off" "$p"

# ---- the workflow's steps, run ----
echo "the Check step"
wf run "$UPD" Check >"$WORK/check.sh"
wf run "$UPD" Update >"$WORK/update.sh"
check_step() { # check_step <project> [VAR=value...]: the Check step as GitHub runs it; output in $WORK/out, status in RC
  local d=$1
  shift
  : >"$REQLOG"
  : >"$WORK/ghout"
  rm -f "$SENT"
  RC=0
  (cd "$d" && env -u REF PATH="$BIN:$PATH" GITHUB_OUTPUT="$WORK/ghout" "$@" bash -e "$WORK/check.sh") >"$WORK/out" 2>&1 </dev/null || RC=$?
}
update_skipped() { # the Update step's if:, given what the Check step wrote to GITHUB_OUTPUT, skips it
  local st r
  st=$(sed -n 's/^state=//p' "$WORK/ghout" | tail -n 1)
  r=$(wf_ctx OUT_CHECK_STATE="$st" node "$WF" stepif "$UPD" Update 2>&1)
  [ "$r" = skip ] || echo "the Update step would run (state '$st'): $r"
}
step_refused() { # step_refused <value>: the Check step failed, named the value and vX.Y.Z, wrote no output, ran nothing
  [ "$RC" -ne 0 ] || printf 'the Check step succeeded with REF=%q\n' "$1"
  grep -qF -- "$1" "$WORK/out" || printf 'the Check step does not name %q: %s\n' "$1" "$(cat "$WORK/out")"
  grep -qF 'vX.Y.Z' "$WORK/out" || printf 'the Check step does not give vX.Y.Z for %q: %s\n' "$1" "$(cat "$WORK/out")"
  [ ! -s "$WORK/ghout" ] || printf 'the Check step wrote to GITHUB_OUTPUT for %q: %s\n' "$1" "$(cat "$WORK/ghout")"
  update_skipped
  no_sentinel "$1"
}
p=""
for v in "bad tag" "v1.2.3; touch $SENT" "\$(touch $SENT)" "\`touch $SENT\`"; do
  check_step "$P081" REF="$v"
  acc p step_refused "$v"
done
expect "TC-013 the Check step with REF='bad tag' (or a command in it) fails naming the value and vX.Y.Z; no output, no Update, nothing runs" "$p"

p=""
check_step "$P082" REF=
[ "$RC" = 0 ] || p+="REF empty: exit $RC: $(cat "$WORK/out")"$'\n'
grep -qx 'state=available' "$WORK/ghout" && grep -qx 'tag=v1.2.3' "$WORK/ghout" || p+="REF empty: GITHUB_OUTPUT is: $(cat "$WORK/ghout")"$'\n'
check_step "$P082"
[ "$RC" = 0 ] || p+="no REF (the schedule): exit $RC: $(cat "$WORK/out")"$'\n'
grep -qx 'state=available' "$WORK/ghout" && grep -qx 'tag=v1.2.3' "$WORK/ghout" || p+="no REF (the schedule): GITHUB_OUTPUT is: $(cat "$WORK/ghout")"$'\n'
expect "TC-014 the Check step with an empty or no REF checks the latest release: state=available, tag=v1.2.3" "$p"

p=""
check_step "$P081" REF=v0.8.2
[ "$RC" = 0 ] || p+="exit $RC: $(cat "$WORK/out")"$'\n'
grep -qx 'tag=v0.8.2' "$WORK/ghout" || p+="GITHUB_OUTPUT is: $(cat "$WORK/ghout")"$'\n'
expect "TC-015 the Check step with REF=v0.8.2 targets that release, not the latest: tag=v0.8.2" "$p"

echo "the Update step"
QN=0
Q=""
update_step() { # update_step [VAR=value...]: the Update step, TAG=v1.2.3, in a fresh project $Q (stub factory, bare origin)
  QN=$((QN + 1))
  Q=$WORK/q$QN
  git init -q --bare "$Q.git"
  mkdir -p "$Q/.factory/core/bin" "$WORK/rt$QN"
  # Stands in for `factory update`: changes one file and writes the summary, without upgrade notes or files to merge.
  cat >"$Q/.factory/core/bin/factory" <<'EOF'
#!/usr/bin/env bash
s=""
while [ $# -gt 0 ]; do [ "$1" != --summary ] || s=$2; shift; done
echo 1.2.3 >.factory/updated.txt
printf 'Updates the agent factory from **0.8.2** to **v1.2.3** (fixture), with `factory update`.\n\n## Upgrade notes\n\n' >"$s"
EOF
  chmod +x "$Q/.factory/core/bin/factory"
  {
    git -C "$Q" init -q -b main && G -C "$Q" add -A && G -C "$Q" commit -q -m install &&
      git -C "$Q" remote add origin "$Q.git" && git -C "$Q" push -q origin main
  } >/dev/null 2>&1
  rm -f "$GHSTATE/issue.md" "$GHSTATE/pr" "$SENT"
  : >"$WORK/ghout"
  RC=0
  (cd "$Q" && env -u FACTORY_GIT_NAME -u FACTORY_GIT_EMAIL -u FACTORY_UPDATES PATH="$BIN:$PATH" \
    GIT_CONFIG_GLOBAL="$WORK/gitconfig" GIT_CONFIG_NOSYSTEM=1 GITHUB_OUTPUT="$WORK/ghout" RUNNER_TEMP="$WORK/rt$QN" \
    TAG=v1.2.3 BASE=main "$@" bash -e "$WORK/update.sh") >"$WORK/out" 2>&1 </dev/null || RC=$?
}
step_ok() { [ "$RC" = 0 ] || printf 'the Update step failed (%s): %s\n' "$RC" "$(tail -n 5 "$WORK/out")"; }
# git drops quotes and spaces at the ends of an identity when it writes a commit (`O'Brien "x"` is committed as
# `O'Brien "x`), so the name the step gives git is read back from the repository's configuration, as the step sets it.
configured_name() { git -C "$Q" config user.name; }
committed() { git -C "$Q" log -1 --format="$1" factory/update-v1.2.3 2>/dev/null; }

update_step FACTORY_GIT_NAME="O'Brien \"x\"" FACTORY_GIT_EMAIL=ob@example.com FACTORY_UPDATES=pr
p=""
acc p step_ok
[ "$(configured_name)" = "O'Brien \"x\"" ] || p+="the commit author's name is $(configured_name), not O'Brien \"x\""$'\n'
[ "$(committed %ae)" = ob@example.com ] || p+="the commit author's email is '$(committed %ae)', not ob@example.com"$'\n'
expect "TC-017 with FACTORY_GIT_NAME=O'Brien \"x\" the update commit is authored by exactly that name and FACTORY_GIT_EMAIL" "$p"

p=""
for name in "\$(touch $SENT)" "\`touch $SENT\`" 'back\slash and space '; do
  update_step FACTORY_GIT_NAME="$name" FACTORY_GIT_EMAIL=ob@example.com FACTORY_UPDATES=pr
  acc p step_ok
  [ "$(configured_name)" = "$name" ] || p+="FACTORY_GIT_NAME=$(printf '%q' "$name") became $(printf '%q' "$(configured_name)")"$'\n'
  acc p no_sentinel "$name"
done
expect "TC-017 a FACTORY_GIT_NAME with \$( ), backticks, a backslash or a trailing space is used verbatim and runs nothing" "$p"

p=""
update_step FACTORY_UPDATES=pr
acc p step_ok
[ "$(committed '%an <%ae>')" = "agent-factory <agent-factory@users.noreply.github.com>" ] || p+="unset: the author is '$(committed '%an <%ae>')'"$'\n'
update_step FACTORY_GIT_NAME= FACTORY_GIT_EMAIL= FACTORY_UPDATES=pr
acc p step_ok
[ "$(committed '%an <%ae>')" = "agent-factory <agent-factory@users.noreply.github.com>" ] || p+="empty: the author is '$(committed '%an <%ae>')'"$'\n'
expect "TC-018 with FACTORY_GIT_NAME and FACTORY_GIT_EMAIL unset or empty the author is agent-factory <agent-factory@users.noreply.github.com>" "$p"

# The script GitHub writes for the step, for two sets of repository variables: identical when no ${{ }} reads them.
render() { wf_ctx OUT_CHECK_STATE=available OUT_CHECK_TAG=v1.2.3 CTX_EVENT=schedule CTX_OWNER=acme "$@" node "$WF" render "$UPD" Update 2>&1; }
render VAR_FACTORY_GIT_NAME=Alice VAR_FACTORY_GIT_EMAIL=alice@example.com VAR_FACTORY_UPDATES=pr >"$WORK/script-a.sh"
render VAR_FACTORY_GIT_NAME="O'Brien \"x\"" VAR_FACTORY_GIT_EMAIL=ob@example.com VAR_FACTORY_UPDATES=auto >"$WORK/script-b.sh"
render VAR_FACTORY_GIT_NAME="\$(id)" VAR_FACTORY_UPDATES="x\"; touch $SENT; \"" >"$WORK/script-c.sh"
p=""
[ -s "$WORK/script-a.sh" ] || p+="the Update step has no script"$'\n'
cmp -s "$WORK/script-a.sh" "$WORK/script-b.sh" || p+="the script changes with the variables: $(diff "$WORK/script-a.sh" "$WORK/script-b.sh" | grep '^[<>]' | head -4)"$'\n'
cmp -s "$WORK/script-a.sh" "$WORK/script-c.sh" || p+="the script changes with hostile variables: $(diff "$WORK/script-a.sh" "$WORK/script-c.sh" | grep '^[<>]' | head -4)"$'\n'
expect "TC-019 the Update step's script is byte-identical whatever FACTORY_GIT_NAME, FACTORY_GIT_EMAIL and FACTORY_UPDATES hold" "$p"

notice_says() { # notice_says <text>: the factory-update issue's text contains it
  grep -qF -- "$1" "$GHSTATE/issue.md" 2>/dev/null || printf 'the issue text does not say "%s": %s\n' "$1" "$(cat "$GHSTATE/issue.md" 2>/dev/null | head -2)"
}
p=""
update_step FACTORY_UPDATES=auto
acc p step_ok
acc p notice_says "merged as soon as its checks pass"
update_step FACTORY_UPDATES=pr
acc p step_ok
acc p notice_says "Review the pull request"
update_step FACTORY_UPDATES="x\"; touch $SENT; \""
acc p step_ok
acc p notice_says "Review the pull request"
acc p no_sentinel "FACTORY_UPDATES"
expect "TC-019 FACTORY_UPDATES=auto announces the automatic merge, pr and a hostile value ask for a review and run nothing" "$p"

# ---- the documentation ----
echo "the documentation"
p=""
wf para core/docs/UPDATING.md 'owner' 'vX\.Y\.Z' '--ref' 'empty' ||
  p+="core/docs/UPDATING.md has no paragraph saying only the owner runs factory-update by hand and ref / --ref is vX.Y.Z or empty"$'\n'
expect "TC-020 UPDATING.md says the owner alone runs factory-update by hand, and ref / factory update --ref is vX.Y.Z or empty" "$p"

p=""
wf para docs/SECURITY.md 'input' 'variable' 'data' 'shell' ||
  p+="docs/SECURITY.md has no paragraph saying workflow inputs and variables reach scripts as data, not shell code"$'\n'
wf para docs/SECURITY.md 'factory-update' 'owner' ||
  p+="docs/SECURITY.md has no paragraph saying manual runs of factory-update are owner-only"$'\n'
expect "TC-021 SECURITY.md says inputs and variables are passed as data, never shell code, and factory-update runs by hand only for the owner" "$p"

# shellcheck disable=SC2016 # the backticks are Markdown
SENTENCE='`factory update --ref` and the factory-update workflow accept only a release tag `vX.Y.Z` (or nothing for the latest release); the workflow passes its input and variables as data and runs by hand only for the repository owner.'
p=""
frags=()
for f in changelog.d/*.md; do
  [ -f "$f" ] && [ "$f" != changelog.d/README.md ] && grep -qF -- "$SENTENCE" "$f" && frags+=("$f")
done
[ "${#frags[@]}" -gt 0 ] || grep -qF -- "$SENTENCE" CHANGELOG.md || p+="neither CHANGELOG.md nor a changelog.d/ fragment has the sentence of FR-UPDATEREF-009"$'\n'
for f in "${frags[@]}"; do o=$(tools/release.sh check "$f") || p+="$o"$'\n'; done
expect "TC-022 the changelog says factory update --ref and the workflow accept only vX.Y.Z, pass data and run by hand for the owner, in a well-formed fragment" "$p"

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
