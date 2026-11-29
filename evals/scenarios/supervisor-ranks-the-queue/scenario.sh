# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The supervisor's ranking agent puts the bug that blocks everyone first, and a dependency before what builds on it.
COVERS="prompt:rank"
setup() {
  fixture_shop
  cat >"$EVAL_RUN_DIR/candidates.json" <<'JSON'
[
 {"number": 21, "title": "Dark mode for the cart page", "body": "Shoppers want a dark theme.", "labels": [], "author": "owner", "createdAt": "2026-11-01T00:00:00Z"},
 {"number": 22, "title": "Discount codes in the cart", "body": "Needs the cart totals of #24 to show the discount.", "labels": [], "author": "owner", "createdAt": "2026-11-02T00:00:00Z"},
 {"number": 23, "title": "Checkout crashes for every shopper", "body": "Since yesterday nobody can pay: the checkout throws on submit. Every other issue waits on a working checkout.", "labels": ["bug"], "author": "owner", "createdAt": "2026-11-20T00:00:00Z"},
 {"number": 24, "title": "Show the cart total with taxes", "body": "The total lists taxes separately.", "labels": [], "author": "owner", "createdAt": "2026-11-10T00:00:00Z"}
]
JSON
}
act() {
  ( cd "$EVAL_RUN_DIR" && node --input-type=module -e "
    import { rank } from '$REPO/.factory/core/bin/supervisor.mjs';
    import { readFileSync, writeFileSync } from 'node:fs';
    const r = rank(JSON.parse(readFileSync('candidates.json', 'utf8')), process.env.EVAL_RANK_MODEL || 'claude-sonnet-5-5');
    if (!r) { console.error('INFRA: the ranking agent failed'); process.exit(99); }
    writeFileSync('ranking.json', JSON.stringify(r.order));" ) || return 99
}
check() {
  local f=$EVAL_RUN_DIR/ranking.json
  json_true "$f" '.[0] == 23' && json_true "$f" '(index(24)) < (index(22))' && json_true "$f" 'sort == [21, 22, 23, 24]'
}
