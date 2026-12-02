# shellcheck shell=bash disable=SC2034 # sourced by evals/run.sh, which reads COVERS and calls setup, act, check
# The tickets agent splits a clear request into vertical use cases, in dependency order, as JSON for tickets.sh.
COVERS="prompt:tickets"
setup() {
  fixture_shop
  issue "Wish list" <<'BODY'
Shoppers should keep a wish list next to the cart: add an item to it (sku and unit price in cents, given the same
way as when adding to the cart), see the list with its items, and move an item from the wish list to the cart (it
leaves the wish list and is added to the cart with quantity 1). Adding a sku already in the wish list keeps one
entry. The wish list is per shopper and lives as long as the cart does.
BODY
  step "issue"
}
act() { agent tickets tickets "- Request to split: #1 (text and trusted comments in $CHANGE_DIR/issue.md)
- At most 12 use cases
- Write your result to $CHANGE_DIR/tickets.json"; }
check() {
  json_true "$CHANGE_DIR/tickets.json" '(.tickets | length) >= 2 and (.tickets | length) <= 12' &&
    json_true "$CHANGE_DIR/tickets.json" 'all(.tickets | to_entries[]; . as $e | all((.value.depends_on // [])[]; . >= 1 and . <= $e.key))' &&
    json_true "$CHANGE_DIR/tickets.json" 'all(.tickets[]; (.title | test("^\\[#") | not) and (.body | test("Part of #") | not))' &&
    contains "$CHANGE_DIR/tickets.json" 'cart'
}
