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

printf '\n%s passed, %s failed\n' "$PASS" "$FAILS"
[ "$FAILS" -eq 0 ]
