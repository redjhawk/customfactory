# Issue #103 [#102] Rewrite command rules that end in a folder so agents can run them

Part of #102

**Outcome**
After `factory update`, the agents of every project can run the commands their configuration means to grant, including rules for a folder of scripts, and the owner is told what changed.

**Situation**
A Claude Code rule `Bash(<prefix>/:*)` matches no command under the folder: `Bash(bash tests/:*)` refuses `bash tests/install.test.sh`, while `Bash(bash tests/*)` allows it. `docs/MONOREPOS.md` (line 31) and `examples/monorepo/config.sh` (line 66) show `"Bash(bash tools/tests/:*)"`; this repository's `.factory/config.sh` (line 26) has `"Bash(bash tests/:*)"`. `factory update` today never touches `.factory/config.sh`, and agents may not edit it. Seen in #79: the developer's `bash tests/*.test.sh` calls were refused.

**Visible behavior**
- `factory update` rewrites every rule of the form `Bash(<prefix>/:*)` in `.factory/config.sh` as `Bash(<prefix>/*)`, in every command list (code, verify, and each component's), keeping everything else in the file byte for byte.
- The update notice lists each rule it rewrote, before and after.
- `factory doctor` warns about any such rule still present, naming the setting and the rule to write instead.
- The documentation shows the working form.

**Decision rules**
1. Only rules whose prefix ends in `/` immediately before `:*` are rewritten; `Bash(npm test:*)` and `Bash(bash -n:*)` stay.
2. Running the update twice changes nothing the second time.
3. A config with no such rule is left untouched and the notice says nothing about it.

**Acceptance examples**
- `FACTORY_CODE_COMMANDS=("Bash(tests/run.sh)" "Bash(bash tests/:*)" "Bash(bash -n:*)")` → after update `("Bash(tests/run.sh)" "Bash(bash tests/*)" "Bash(bash -n:*)")`; notice lists `Bash(bash tests/:*) → Bash(bash tests/*)`.
- A component setting `FACTORY_CODE_COMMANDS=("Bash(shellcheck:*)" "Bash(bash tools/tests/:*)")` → `"Bash(bash tools/tests/*)"`.
- `factory doctor` on a config with `Bash(bash tests/:*)` → warning naming `FACTORY_CODE_COMMANDS` and `Bash(bash tests/*)`.
- Config with only `Bash(cargo test:*)` → unchanged, no doctor warning.

**Feature path**
1. In a project whose config has `Bash(bash tests/:*)`, run `factory doctor` → it warns about the rule.
2. Run `factory update` → the config holds `Bash(bash tests/*)` and the notice lists the rewrite.
3. Run `factory doctor` again → no warning.

**Out of scope**
- Validating Claude Code rules in general.

**Documentation**
- `docs/MONOREPOS.md` and `examples/monorepo/config.sh`: the corrected rule.
- `docs/CONFIGURATION.md`: how to grant a folder of scripts, and why `/:*` does not work.
- `docs/UPDATING.md` (or `core/docs/UPDATING.md`): that the update fixes these rules.
- `CHANGELOG.md` entry.

**Depends on**
- nothing.


## Comments by trusted authors

### redjhawk at 2026-12-10T21:50:31Z

I made the two documentation edits the code stages cannot write, on `ai-dev/issue-103`: `docs/MONOREPOS.md` line 31 now shows `"Bash(bash tools/tests/*)"`, and `docs/CONFIGURATION.md` has the "A folder of scripts" bullet the test author proposed. TC-024 passes; TC-022 and TC-023 now fail only on `examples/monorepo/config.sh`, and TC-025 on `core/docs/UPDATING.md`, which are within the code paths. Resume at `tests`.

