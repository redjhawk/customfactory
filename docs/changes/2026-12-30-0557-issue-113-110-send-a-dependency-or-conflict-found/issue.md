# Issue #113 [#110] Send a dependency or conflict found in the implementation back to the technical specification

Part of #110

**Outcome**
A dependency the technical specification missed is decided in one place, with the owner, instead of stopping the change half-built.

**Situation**
#111 makes `techspec` ask for dependencies; #112 makes `implement` stop with `dependency` or `conflict`. Today `implement`'s `dependency` stops straight for the owner.

**Visible behavior**
- An `implement` stop with `dependency` or `conflict` sends the change back to `techspec` with the developer's report; `techspec` asks the owner as in #111.
- After the answer, the change continues from `tests`: it merges the base branch (with the package, if accepted) and revises the tests if the plan changed, then `implement` again.
- A `factory:small` change, with no `techspec`, goes back to `spec`.
- The issue shows the return to `techspec` and its cause.

**Decision rules**
1. The return counts as a round (`FACTORY_MAX_ROUNDS`).

**Acceptance examples**
- `implement` stops with `dependency` for `pino` → the change is at `techspec` and `questions.md` asks for `pino`; the owner adds it → `tests`, then `implement` passes.
- Small change, `implement` stops with `conflict` → back at `spec` with the question.

**Feature path**
1. Make `implement` stop with a dependency → the issue shows the change back at `techspec` and the question; answer it → the change goes on to `tests` and `implement`.

**Out of scope**
- Dependencies of other stages (verify tools).

**Documentation**
- `core/docs/WORKFLOW.md` (the return and its round), `docs/OPERATING.md`.
- Tests for the return in `tests/` (script logic, no agent).
- `CHANGELOG.md` entry.

**Depends on**
- #111 Ask the owner for a new dependency in the technical specification
- #112 Never leave a requirement unbuilt in the implementation


## Comments by trusted authors

