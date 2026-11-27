# Test cases of #1

| ID | Covers | Level | Given / When / Then |
|---|---|---|---|
| TC-005 | FR-CART-005 | unit | Given a cart with tea (450 × 2) and cup (1200), When the shopper removes tea, Then the cart lists only cup. |
| TC-006 | FR-CART-005 | unit | Given the same cart, When the shopper removes tea, Then the total is 1200 cents. |
| TC-007 | FR-CART-006 | unit | Given a cart with cup, When the shopper removes tea, Then a ShopError with code `unknown-sku` is raised and the cart still lists cup. |
