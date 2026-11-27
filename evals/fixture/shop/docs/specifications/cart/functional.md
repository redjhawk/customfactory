# Cart

The shopper collects items before paying.

| ID | Requirement |
|---|---|
| FR-CART-001 | The shopper adds an item (sku, unit price in cents, quantity, 1 by default); the cart lists it. |
| FR-CART-002 | Adding a sku already in the cart raises its quantity instead of adding a line. |
| FR-CART-003 | The cart shows its total: the sum of unit price times quantity of every line, in cents. |
| FR-CART-004 | A price that is not a whole, non-negative number of cents, or a quantity below 1, is refused with the reason; the cart does not change. |
