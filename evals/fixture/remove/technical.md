# Cart — technical specification

- TS-CART-005 (FR-CART-005, FR-CART-006): export `removeItem(cart, sku)` from `src/cart.mjs`. It removes the whole line of that sku and returns the cart; a sku without a line raises `ShopError('unknown-sku', …)` and leaves the cart unchanged.
- HTTP API: not affected in this change.
- Tests: `tests/remove.test.mjs` implements TC-005, TC-006, TC-007.
