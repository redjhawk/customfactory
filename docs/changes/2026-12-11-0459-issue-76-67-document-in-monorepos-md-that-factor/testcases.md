# Test cases: issue #76, document in MONOREPOS.md that factory setup runs every component's project_setup

All cases are static documentation checks, added to `tests/static.test.sh` with its `expect` helper (grep on the tracked file, run offline by `tests/run.sh`). The file is read as text; expected values are literal phrases, not computed from the guide. The behaviour the guide describes is proved by the cases TC-001 to TC-019 of issue #67 (`docs/changes/2026-12-04-2307-issue-67-factory-setup-runs-no-component-s-projec/testcases.md`), which this change does not repeat.

IDs continue after the highest `TC-` ID already used in `tests/` (the test author checks and renumbers if needed; the numbers below are the catalogue's own).

| ID | Covers | Level | Given / When / Then | Corner cases |
|---|---|---|---|---|
| TC-024 | FR-SETUP-009, UC-SETUP-004 | unit (static check) | Given `docs/MONOREPOS.md`. When the check looks for the line that lists a component's functions ("**Per component**", the one naming `project_setup`) and for the line that explains installing toolchains (step "Check the runner has every toolchain"). Then both lines exist and each contains the literal `factory setup`. | Guards against the sentence being added elsewhere only; either line missing fails. |
| TC-025 | FR-SETUP-009, UC-SETUP-004 | unit (static check) | Given `docs/MONOREPOS.md`. When the check reads the bullet that starts with "`project_setup` runs for every component". Then that bullet contains `factory setup`, `Prepare`, and `project_setup` together, and the words `order of` `FACTORY_COMPONENTS`, and `its own component`. | Order and per-component binding are both stated; the Prepare step is named, not only the command. |
| TC-026 | FR-SETUP-009, UC-SETUP-004 | unit (static check) | Given the same bullet. When the check looks for the failure rule. Then it contains the literal `stops at the first one that fails` (or `first failure`). | Failure semantics stated, not just success order. |
| TC-027 | FR-SETUP-009, UC-SETUP-004 | unit (static check) | Given the "**Per component**" line. When the check looks for the top-level rule. Then it contains `top-level` `project_setup` and `ignored`. | Top-level `project_setup` stays ignored once components are declared. |
| TC-028 | FR-SETUP-009, UC-SETUP-004 | unit (static check) | Given `docs/MONOREPOS.md`. When the check looks for the workaround note. Then one line contains `.factory/local/gates.sh`, `remove`, and `twice` (the setup would run twice). | The owner who still has the workaround is told to delete it and why. |
| TC-029 | FR-SETUP-009, UC-SETUP-004 | unit (static check) | Given the toolchain step (step 6). When the check reads it. Then it says `project_setup` is run by `factory setup` for every component (the old wording that left the run time unsaid is gone: no `which runs` phrase without `every component`). | Step 6 and the component list agree; the toolchain step does not imply only one setup runs. |
| TC-030 | FR-SETUP-009, UC-SETUP-004 | unit (static check) | Given the guide after the change. When `tests/static.test.sh` runs in full. Then the existing checks still pass, including the link and folder-command-rule checks (TC-022, TC-023) on `docs/MONOREPOS.md`, and the file has no dead relative links. | Regression: the new text must not break the other guide checks. |
| TC-031 | FR-SETUP-009, UC-SETUP-004 | unit (static check) | Given the guide's claim (setup runs every component's `project_setup`, order, stop at first failure, top-level ignored). When the check compares with `docs/specifications/setup/functional.md` FR-SETUP-002, 007 and Exclusions. Then those specification lines exist (the guide does not describe behaviour the specification lacks). | Consistency between guide and specification; deleted requirement fails. |

## Coverage

- FR-SETUP-009: TC-024 to TC-031.
- UC-SETUP-004: main flow steps 1 to 6 (TC-024, 025, 026, 029), top-level alternative (TC-027), gates.sh alternative (TC-028).
- Acceptance criterion 9: TC-025, 026, 027, 028.
- The user flow (an owner reads the guide) has no running system; the end-to-end behaviour the guide promises is already covered by TC-019 of #67 (workflow invocation of `factory setup`).
