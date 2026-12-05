# Blocking review findings (round 1)

## R1-01 [spec] `core/bin/lib.sh:146`

FR-SETUP-007: "When a component's project_setup fails (non-zero status), factory setup stops there ... and exits with a non-zero status." The subshell runs as the left side of `||` (`( activate_component "$c" && project_setup ) || rc=$?`). Bash ignores `set -e` for every command inside a `||` list, including inside the subshell, so a multi-command component setup such as `project_setup() { cargo fetch --locked ...; touch .ready; }` or `{ ./gradlew ... ; echo done; }` keeps going after the fetch fails and returns the status of its last command (0). The component is then reported as prepared and the Prepare step passes, which is the silent failure #67 is about. The flat path (`project_setup` called directly at line 142 under the entry point's `set -euo pipefail`) stops at the first failing command, so the two configurations behave differently. Suggested fix: run the subshell outside an `||`/`&&` context so errexit stays on inside it, for example `set +e; ( set -e; activate_component "$c"; project_setup ); rc=$?; set -e`, then test `rc`.

Triage: Confirmed at core/bin/lib.sh:146: the subshell is the left side of `||`, so bash turns off errexit inside it. A component `project_setup` such as `cargo fetch ...; touch .ready` returns 0 after the fetch fails, and setup reports success. That is the silent failure FR-SETUP-007 forbids. The flat path at line 142 runs under the entry point's `set -euo pipefail` and stops at the first failing command, so the two configurations behave differently.

