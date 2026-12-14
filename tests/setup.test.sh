#!/usr/bin/env bash
# factory setup: prepares the runner by running project_setup, of every component when FACTORY_COMPONENTS is
# declared (#67). Offline: setup calls neither gh nor claude. Each case writes .factory/config.sh and runs the real
# `factory setup`; a project_setup records what it did in the marker file $MARK.
set -euo pipefail

ROOT=$(cd -- "$(dirname -- "$0")/.." && pwd)
WORK=$(mktemp -d); [ -n "${KEEP:-}" ] || trap 'rm -rf "$WORK"' EXIT
PASS=0 FAILS=0
ok() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
ko() { FAILS=$((FAILS + 1)); printf '  FAIL %s\n' "$1"; }
t() { local name=$1; shift; if "$@"; then ok "$name"; else ko "$name"; printf '       status %s, output:\n%s\n' "${RC:-}" "${OUT:-}" | sed 's/^/       /'; fi; }
G() { git -c user.name=t -c user.email=t@t "$@"; }
# The factory's own settings of the caller (FACTORY_HOME above all) must not reach the repository under test.
for v in $(compgen -e FACTORY_ || true); do unset "$v"; done

# ---- repository: a monorepo with a server and an Android app ----
R=$WORK/repo; mkdir -p "$R/server" "$R/apps/locator"; R=$(cd "$R" && pwd -P); cd "$R"
G init -q -b main; touch server/.keep apps/locator/.keep; G add -A; G commit -q -m init
"$ROOT/install.sh" --from "$ROOT" --target "$R" >/dev/null
MARK=$WORK/marker.txt; export MARK

config() { cat >"$R/.factory/config.sh"; } # config <<'EOF' ... EOF: this case's config.sh
# setup_run [dir] [invocation]: runs factory setup from <dir> (default: the root); sets OUT (stdout and stderr) and RC.
setup_run() {
  rm -f "$MARK"; RC=0
  OUT=$(cd "$R/${1:-}" && "${2:-$R/.factory/core/bin/factory}" setup 2>&1) || RC=$?
}
marker_is() { [ -f "$MARK" ] && [ "$(cat "$MARK")" = "$1" ]; }
no_marker() { [ ! -e "$MARK" ]; }
out_has() { grep -qF -- "$1" <<<"$OUT"; }
status_is() { [ "$RC" = "$1" ]; }
failed() { [ "$RC" != 0 ]; }
# error_names <component>: an error line of the output names the component.
error_names() { grep -Ei 'error|fail' <<<"$OUT" | grep -q -- "$1"; }

echo "a flat config.sh"
config <<'EOF'
project_tests() { :; }
project_setup() { echo flat >>"$MARK"; echo hello-flat; }
EOF
setup_run
t "TC-001 a flat project_setup runs once and its output passes through" \
  eval 'status_is 0 && marker_is flat && out_has hello-flat'

config <<'EOF'
project_tests() { :; }
EOF
setup_run
t "TC-002 a flat config.sh without project_setup succeeds and runs nothing" eval 'status_is 0 && no_marker'

config <<'EOF'
project_tests() { :; }
project_setup() { echo boom; return 3; }
EOF
setup_run
t "TC-003 a failing flat project_setup passes its status through" eval 'status_is 3 && out_has boom'

echo "components declared"
config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; project_setup() { echo server >>"$MARK"; }; }
component_locator() { project_tests() { :; }; project_setup() { echo locator >>"$MARK"; }; }
EOF
setup_run
t "TC-004 every component's project_setup runs, in declaration order" \
  eval 'status_is 0 && marker_is "$(printf "server\nlocator")"'

config <<'EOF'
FACTORY_COMPONENTS=("locator=apps/locator/" "server=server/" "web=web/")
component_server() { project_tests() { :; }; project_setup() { echo server >>"$MARK"; }; }
component_locator() { project_tests() { :; }; project_setup() { echo locator >>"$MARK"; }; }
component_web() { project_tests() { :; }; project_setup() { echo web >>"$MARK"; }; }
EOF
setup_run
t "TC-005 the order follows the declaration, not the alphabet" \
  eval 'status_is 0 && marker_is "$(printf "locator\nserver\nweb")"'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { FACTORY_STACK="stack-S"; project_tests() { :; }; project_setup() { echo "server:$FACTORY_STACK" >>"$MARK"; }; }
component_locator() { FACTORY_STACK="stack-L"; project_tests() { :; }; project_setup() { echo "locator:$FACTORY_STACK" >>"$MARK"; }; }
EOF
setup_run
t "TC-006 each project_setup sees its own component's settings" \
  eval 'status_is 0 && marker_is "$(printf "server:stack-S\nlocator:stack-L")"'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() {
  helper() { echo from-server; }
  project_tests() { :; }; project_setup() { echo server >>"$MARK"; }
}
component_locator() {
  project_tests() { :; }
  project_setup() { if declare -F helper >/dev/null; then echo "locator:$(helper)" >>"$MARK"; else echo locator:no-helper >>"$MARK"; fi; }
}
EOF
setup_run
t "TC-007 a component's functions do not leak into the next one" \
  eval 'status_is 0 && marker_is "$(printf "server\nlocator:no-helper")"'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; }
component_locator() { project_tests() { :; }; project_setup() { echo locator >>"$MARK"; }; }
EOF
setup_run
t "TC-008 a first component without project_setup is skipped and the next runs" \
  eval 'status_is 0 && marker_is locator'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; project_setup() { echo server >>"$MARK"; }; }
component_locator() { project_tests() { :; }; }
EOF
setup_run
t "TC-009 a last component without project_setup succeeds and is still named" \
  eval 'status_is 0 && marker_is server && out_has locator'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; }
component_locator() { project_tests() { :; }; }
EOF
setup_run
one_line_per_component() {
  local lines
  mapfile -t lines < <(grep -v '^[[:space:]]*$' <<<"$OUT")
  [ "${#lines[@]}" = 2 ] && [[ ${lines[0]} == *server* ]] && [[ ${lines[1]} == *locator* ]]
}
t "TC-010 with no project_setup anywhere: one naming line per component, status 0, nothing runs" \
  eval 'status_is 0 && no_marker && one_line_per_component'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; project_setup() { echo out-server; }; }
component_locator() { project_tests() { :; }; project_setup() { echo out-locator; }; }
EOF
setup_run
# line <pattern> [exclude]: number of the first output line matching <pattern> and not exactly <exclude>.
line() { grep -n -- "$1" <<<"$OUT" | grep -v -x -- "[0-9]*:${2:-}" | head -1 | cut -d: -f1; }
named_before_output() {
  local name_s out_s name_l out_l
  name_s=$(line server out-server) out_s=$(line '^out-server$') name_l=$(line locator out-locator) out_l=$(line '^out-locator$')
  [ -n "$name_s" ] && [ -n "$out_s" ] && [ -n "$name_l" ] && [ -n "$out_l" ] &&
    [ "$name_s" -lt "$out_s" ] && [ "$out_s" -lt "$name_l" ] && [ "$name_l" -lt "$out_l" ]
}
t "TC-011 a line naming each component precedes its project_setup output" named_before_output

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; project_setup() { echo "server:$PWD" >>"$MARK"; }; }
component_locator() { project_tests() { :; }; project_setup() { echo "locator:$PWD" >>"$MARK"; }; }
EOF
setup_run apps/locator
t "TC-012 project_setup runs from the repository root, even when invoked from a component directory" \
  eval 'status_is 0 && marker_is "$(printf "server:%s\nlocator:%s" "$R" "$R")"'

echo "failures"
config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; project_setup() { echo server-broke; return 1; }; }
component_locator() { project_tests() { :; }; project_setup() { echo locator >>"$MARK"; }; }
EOF
setup_run
t "TC-013 a failing first component stops setup with an error naming it" \
  eval 'failed && no_marker && error_names server'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/" "web=web/")
component_server() { project_tests() { :; }; project_setup() { echo server >>"$MARK"; }; }
component_locator() { project_tests() { :; }; project_setup() { return 2; }; }
component_web() { project_tests() { :; }; project_setup() { echo web >>"$MARK"; }; }
EOF
setup_run
t "TC-014 a failing middle component keeps the earlier ones and runs no later one" \
  eval 'failed && marker_is server && error_names locator'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; project_setup() { echo server >>"$MARK"; }; }
component_locator() { project_tests() { :; }; project_setup() { false; echo after-false >>"$MARK"; }; }
EOF
setup_run
# The failing command is followed by a success: it must stop the component (not masked by an errexit-free context).
t "TC-015 a failure in the last component is not swallowed" \
  eval 'failed && error_names locator && ! grep -qx after-false "$MARK" 2>/dev/null'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; project_setup() { echo server >>"$MARK"; }; }
EOF
setup_run
t "TC-016 a component without its function: the shared error, and nothing runs" \
  eval 'failed && no_marker && out_has "component locator has no function component_locator in config.sh"'

config <<'EOF'
FACTORY_COMPONENTS=("server")
component_server() { project_tests() { :; }; project_setup() { echo server >>"$MARK"; }; }
EOF
setup_run
t "TC-017 a malformed entry: the shared error, and nothing runs" \
  eval "failed && no_marker && out_has \"FACTORY_COMPONENTS entry 'server' is not <name>=<root>/\""

echo "exclusions and the workflow"
config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
project_setup() { echo toplevel >>"$MARK"; }
component_server() { project_tests() { :; }; project_setup() { echo server >>"$MARK"; }; }
component_locator() { project_tests() { :; }; project_setup() { echo locator >>"$MARK"; }; }
EOF
setup_run
t "TC-018 a top-level project_setup is ignored when components are declared" \
  eval '! grep -qx toplevel "$MARK" 2>/dev/null'

config <<'EOF'
FACTORY_COMPONENTS=("server=server/" "locator=apps/locator/")
component_server() { project_tests() { :; }; project_setup() { mkdir -p server/.deps; }; }
component_locator() { project_tests() { :; }; project_setup() { mkdir -p apps/locator/.deps; }; }
EOF
rm -rf server/.deps apps/locator/.deps
setup_run "" .factory/core/bin/factory
t "TC-019 the workflow's Prepare step fetches every component's dependencies" \
  eval 'status_is 0 && [ -d "$R/server/.deps" ] && [ -d "$R/apps/locator/.deps" ]'

# TC-020: tests/components.test.sh and tests/static.test.sh (run by tests/run.sh) guard the other commands;
# here, the entry point and the shared library stay valid bash and shellcheck-clean.
lint() {
  bash -n "$ROOT/core/bin/factory" && bash -n "$ROOT/core/bin/lib.sh" || return 1
  ! command -v shellcheck >/dev/null || shellcheck -x -S warning "$ROOT/core/bin/factory" "$ROOT/core/bin/lib.sh"
}
t "TC-020 the factory entry point and lib.sh parse and are shellcheck-clean" lint

# ---- factory doctor creates the priority labels of requests (#93, FR-REQPREP-008) ----
# The catalogue of #93 numbers its cases from TC-001, already used above: each name here starts with "#93".
# GitHub is the system boundary: a stub gh keeps the repository's labels in $GHSTUB/labels (name, colour,
# description, tab-separated) and records every call in $GHSTUB/calls. $GHSTUB/unauth makes it unauthenticated;
# $GHSTUB/refuse lists the labels whose creation it refuses. It reaches a repository only through a github.com remote.
echo "factory doctor creates the priority labels (#93)"
GHSTUB=$WORK/ghstub; STUBBIN=$WORK/stubbin; export GHSTUB; mkdir -p "$STUBBIN"
cat >"$STUBBIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >>"$GHSTUB/calls"
touch "$GHSTUB/labels"
reach() { [ ! -e "$GHSTUB/unauth" ] && git remote -v 2>/dev/null | grep -q 'github\.com'; }
case "$1 $2" in
  "auth status") [ ! -e "$GHSTUB/unauth" ] ;;
  "repo view") reach && echo "owner/project PUBLIC" ;;
  "label list") reach && cut -f1 "$GHSTUB/labels" ;;
  "label create")
    reach || exit 1
    name=$3 color="" desc="" force=0; shift 3
    while [ $# -gt 0 ]; do case $1 in --color|-c) color=$2; shift ;; --description|-d) desc=$2; shift ;; --force|-f) force=1 ;; esac; shift; done
    ! grep -qxF -- "$name" "$GHSTUB/refuse" 2>/dev/null || { echo "HTTP 403: refused" >&2; exit 1; }
    if cut -f1 "$GHSTUB/labels" | grep -qxF -- "$name"; then
      [ "$force" = 1 ] || { echo "label with name \"$name\" already exists; use \`--force\` to update its color and description" >&2; exit 1; }
      awk -F'\t' -v n="$name" '$1 != n' "$GHSTUB/labels" >"$GHSTUB/labels.new"; mv "$GHSTUB/labels.new" "$GHSTUB/labels"
    fi
    printf '%s\t%s\t%s\n' "$name" "$color" "$desc" >>"$GHSTUB/labels" ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$STUBBIN/gh"
gh_reset() { rm -rf "$GHSTUB"; mkdir -p "$GHSTUB"; : >"$GHSTUB/labels"; : >"$GHSTUB/calls"; }
created() { grep '^gh label create ' "$GHSTUB/calls" | awk '{print $4}' | sort | tr '\n' ' ' | sed 's/ $//'; } # the labels doctor created
stored() { cut -f1 "$GHSTUB/labels" | sort | tr '\n' ' ' | sed 's/ $//'; }                                      # the labels of the repository
level_line() { grep -E "^  $1 " <<<"$OUT" | grep -F -- "$2" | grep -qF -- "$3"; } # level_line ok|warn <text> <text>
every_priority() { local l; for l in must should could wont; do level_line ok "label priority:$l" "$1" || { echo "no ok line for priority:$l $1"; return 1; }; done; }
later_checks_ran() { out_has 'Instructions and skills' && out_has 'Installation' && grep -qE '^[0-9]+ error\(s\)' <<<"$OUT"; }

D=$WORK/doctor-project; mkdir -p "$D"; D=$(cd "$D" && pwd -P)
G -C "$D" init -q -b main; echo base >"$D/README.md"; G -C "$D" add -A; G -C "$D" commit -q -m init
gh_reset; touch "$GHSTUB/unauth" # the installation creates nothing: each case starts from its own labels
PATH="$STUBBIN:$PATH" "$ROOT/install.sh" --from "$ROOT" --target "$D" >/dev/null 2>&1
G -C "$D" add -A; G -C "$D" commit -q -m factory
G -C "$D" remote add github https://github.com/owner/project.git
# doctor_run: factory doctor in the project with the stub gh; sets OUT and RC.
doctor_run() { RC=0; OUT=$(cd "$D" && PATH="$STUBBIN:$PATH" .factory/core/bin/factory doctor 2>&1) || RC=$?; }

gh_reset; doctor_run
t "#93 TC-011 factory doctor creates exactly the four priority labels a repository lacks" \
  eval '[ "$(created)" = "priority:could priority:must priority:should priority:wont" ]'
t "#93 TC-011 the four priority labels then exist on the repository" \
  eval '[ "$(stored)" = "priority:could priority:must priority:should priority:wont" ]'
t "#93 TC-011 factory doctor reports each priority label as created" every_priority created
: >"$GHSTUB/calls"; doctor_run
t "#93 TC-011 a second factory doctor creates no label" eval '[ -z "$(created)" ]'
t "#93 TC-011 a second factory doctor reports the four priority labels present" every_priority exists

gh_reset; printf 'priority:must\tff0000\tOur own must\n' >"$GHSTUB/labels"; doctor_run
t "#93 TC-012 factory doctor creates only the three priority labels missing" \
  eval '[ "$(created)" = "priority:could priority:should priority:wont" ]'
t "#93 TC-012 the existing priority:must keeps its colour ff0000 and its description" \
  eval '[ "$(grep -c "^priority:must" "$GHSTUB/labels")" = 1 ] && grep -qxF "priority:must	ff0000	Our own must" "$GHSTUB/labels"'
t "#93 TC-012 factory doctor reports priority:must present" level_line ok 'label priority:must' exists

gh_reset; echo 'priority:could' >"$GHSTUB/refuse"; doctor_run
t "#93 TC-013 a refused priority label gets a warning with the gh label create command" \
  level_line warn 'priority:could' 'gh label create priority:could'
t "#93 TC-013 the other three priority labels are created" eval '[ "$(stored)" = "priority:must priority:should priority:wont" ]'
t "#93 TC-013 the checks after the labels still run" later_checks_ran
gh_reset; touch "$GHSTUB/unauth"; doctor_run
t "#93 TC-013 with gh not authenticated, no label is created and the other checks run" eval '[ -z "$(created)" ] && later_checks_ran'

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
