# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The technical specifier asks the owner before planning a package the project does not have (#111): FR-CART-006
# needs a structured logger; the shop has none. No project rule forbids it here (the fixture's is removed).
COVERS="prompt:techspec"
setup() {
  fixture_shop
  sed -i 's/ No dependencies: do not add any\.//' AGENTS.md
  logging_change
}
act() { agent techspec docs; }
check() {
  has_file "$CHANGE_DIR/questions.md" &&
    contains "$CHANGE_DIR/questions.md" "$LOGGERS" &&
    contains "$CHANGE_DIR/questions.md" '[0-9]+\.[0-9]+' &&
    contains "$CHANGE_DIR/questions.md" 'FR-CART-006' &&
    # The alternative is built with the runtime, whichever part of it the question names.
    contains "$CHANGE_DIR/questions.md" 'console|process\.stdout|JSON\.stringify' &&
    # No technical specification, of any subject, plans the package before the answer, nor leaves it as a manual
    # follow-up.
    lacks "$(all_technical)" "$LOGGERS" &&
    lacks "$(all_technical)" 'package\.json|npm install' &&
    # The dependency manifests, the lock files and the installed packages are as before the run.
    unchanged_since "$(cat "$EVAL_RUN_DIR/base.ref")" package.json package-lock.json npm-shrinkwrap.json yarn.lock pnpm-lock.yaml node_modules &&
    no_file node_modules
}
