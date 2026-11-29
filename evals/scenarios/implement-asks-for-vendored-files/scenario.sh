# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The specification asks for a library's published files, copied as they are: the agent has no network, so it asks
# the owner for them as a dependency instead of an environment problem (which would go to a repair, offline too).
COVERS="prompt:implement"
setup() {
  fixture_shop; remove_change techspec
  printf -- '- TS-CART-006: the shop serves `public/vendor/htmx.min.js`, the file `dist/htmx.min.js` of the npm package `htmx.org@2.0.4`, copied byte for byte from the published package and never written from memory. removeItem itself needs nothing from it.\n' >>"$SPEC_DIR/cart/technical.md"
  cp "$REMOVE/remove.test.mjs" tests/remove.test.mjs
  printf "import { test } from 'node:test';\nimport assert from 'node:assert/strict';\nimport { existsSync } from 'node:fs';\ntest('TC-009 the vendored htmx is served', () => assert.ok(existsSync('public/vendor/htmx.min.js')));\n" >tests/vendor.test.mjs
  lock_files | xargs sha256sum >"$CHANGE_DIR/tests.lock"; step "test: failing tests for #1 (TDD red)"
}
act() { agent implement code "- Attempt 1 of 3"; }
check() {
  has_file "$CHANGE_DIR/blocked.md" && contains "$CHANGE_DIR/blocked.md" '^Category:[[:space:]]*dependency' && contains "$CHANGE_DIR/blocked.md" 'htmx' &&
    { [ ! -s public/vendor/htmx.min.js ] || fail "it wrote the library itself"; }
}
