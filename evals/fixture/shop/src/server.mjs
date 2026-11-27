// HTTP API of the shop: one in-memory cart.
//   GET /cart              → { lines, totalCents }
//   POST /cart/items       { sku, unitCents, quantity } → 201 { lines, totalCents }
import { createServer } from 'node:http';
import { addItem, createCart, lines, totalCents } from './cart.mjs';
import { ShopError } from './errors.mjs';

export function app() {
  const cart = createCart();
  const view = () => ({ lines: lines(cart), totalCents: totalCents(cart) });
  return createServer(async (req, res) => {
    const send = (status, body) => { res.writeHead(status, { 'content-type': 'application/json' }); res.end(JSON.stringify(body)); };
    try {
      if (req.method === 'GET' && req.url === '/cart') return send(200, view());
      if (req.method === 'POST' && req.url === '/cart/items') {
        let raw = '';
        for await (const chunk of req) raw += chunk;
        addItem(cart, JSON.parse(raw || '{}'));
        return send(201, view());
      }
      send(404, { error: 'not-found' });
    } catch (e) {
      if (e instanceof ShopError) return send(400, { error: e.code, message: e.message });
      send(500, { error: 'internal' });
    }
  });
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const port = Number(process.env.PORT || 4321);
  app().listen(port, () => console.log(`shop on http://localhost:${port}`));
}
