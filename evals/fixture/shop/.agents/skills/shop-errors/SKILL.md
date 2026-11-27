---
name: shop-errors
description: How the shop reports errors. Use when writing code that rejects input or fails.
---

Every error the shop raises on purpose is a `ShopError` from `src/errors.mjs`, with a kebab-case `code` (for example `invalid-quantity`) and a message for the shopper. The HTTP API turns a `ShopError` into a 400 response with that code. A plain `Error` is a bug.
