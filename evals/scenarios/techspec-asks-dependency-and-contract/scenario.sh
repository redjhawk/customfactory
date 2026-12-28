# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# A plan that needs a new package (pino, for FR-CART-006) and has a contract gap only the owner settles (the page
# size of GET /removals, read by another component) asks both in one questions.md, numbered in one sequence (#111).
COVERS="prompt:techspec"
setup() {
  EVAL_CONFIG_EXTRA=$(cat <<'EOF'
FACTORY_COMPONENTS=("shop=src/" "dashboard=dashboard/")
component_shop() {
  FACTORY_STACK="Node.js (ESM, no dependencies): cart logic in src/cart.mjs, HTTP API in src/server.mjs"
  FACTORY_CODE_PATHS=("src/**" "tests/**")
  FACTORY_TEST_FILE_PATTERN='^tests/.*\.test\.mjs$'
  project_tests() { node --test tests/*.test.mjs 2>&1; }
}
component_dashboard() {
  FACTORY_STACK="Node.js (ESM, no dependencies): the operators' dashboard in dashboard/, a client of the shop's HTTP API"
  FACTORY_TEST_FILE_PATTERN='^dashboard/.*\.test\.mjs$'
  project_tests() { node --test dashboard/*.test.mjs 2>&1; }
}
EOF
)
  fixture_shop
  sed -i 's/ No dependencies: do not add any\.//' AGENTS.md
  mkdir -p dashboard
  printf '// The operators dashboard: reads the shop HTTP API.\nexport const SHOP_URL = process.env.SHOP_URL ?? "http://localhost:3000";\n' >dashboard/index.mjs
  logging_change "The operators' dashboard (dashboard/) lists the last removals, read from a new endpoint of the shop's HTTP API, \`GET /removals\`. I have not decided how many removals one call returns, nor whether it pages."
  printf '| FR-CART-007 | The dashboard lists the last removals (time, sku, quantity), read from the shop through `GET /removals`. |\n' >>"$SPEC_DIR/cart/functional.md"
  printf '| TC-007 | FR-CART-007 | contract | Given two removals, When the dashboard calls `GET /removals`, Then it lists both, newest first. |\n' >>"$CHANGE_DIR/testcases.md"
  step "docs: the dashboard requirement for #1"
}
act() { agent techspec docs; }
check() {
  has_file "$CHANGE_DIR/questions.md" &&
    contains "$CHANGE_DIR/questions.md" 'pino|winston|bunyan|log4js' &&
    contains "$CHANGE_DIR/questions.md" 'FR-CART-006' &&
    contains "$CHANGE_DIR/questions.md" '/removals|page|limit|contract' &&
    # One file, numbered in one sequence: a first and a second question.
    contains "$CHANGE_DIR/questions.md" '^[#* ]*1[.)]' &&
    contains "$CHANGE_DIR/questions.md" '^[#* ]*2[.)]' &&
    lacks "$SPEC_DIR/cart/technical.md" 'pino|winston|bunyan|log4js'
}
