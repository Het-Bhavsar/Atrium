// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import { createServer } from 'node:http';
import { createConnector, MAX_BODY } from './connector.js';

/** At most [max] calls a minute from one caller. */
export function limiter(max, now = () => Date.now()) {
  let calls = new Map();
  let since = now();
  return (who) => {
    if (now() - since >= 60e3) {
      calls = new Map();
      since = now();
    }
    const n = (calls.get(who) ?? 0) + 1;
    calls.set(who, n);
    return n <= max;
  };
}

/** The body, or null when it is too big. The rest of a big one is read and dropped, so the sender still gets an answer. */
async function bodyOf(req) {
  const parts = [];
  let size = 0;
  for await (const part of req) {
    size += part.length;
    if (size > 64 * MAX_BODY) throw new Error('far too big');
    if (size <= MAX_BODY) parts.push(part);
  }
  return size > MAX_BODY ? null : Buffer.concat(parts);
}

/**
 * The connector as a Node server. `store` needs `phones()` as well, for the hourly clean-up.
 * `trustProxy`: take the caller's address from the last X-Forwarded-For entry, the one your own proxy added.
 */
export function connectorServer(store, { origin, perMinute = 120, maxPhones = 1000, trustProxy = false, now } = {}) {
  const handle = createConnector(store, { origin, now, mayAdd: async () => (await store.phones()).length < maxPhones });
  const allowed = limiter(perMinute);
  const server = createServer(async (req, res) => {
    const reply = (status, headers, body) => {
      res.writeHead(status, headers);
      res.end(body);
    };
    const fail = (status, error) => reply(status, { 'content-type': 'application/json', connection: 'close' }, JSON.stringify({ error }));
    try {
      const forwarded = trustProxy && String(req.headers['x-forwarded-for'] ?? '').split(',').at(-1).trim();
      if (req.url !== '/health' && !allowed(forwarded || req.socket.remoteAddress)) return fail(429, 'Too many calls. Wait a minute.');
      const body = await bodyOf(req);
      if (!body) return fail(413, 'Too much data.');
      const r = await handle(new Request(new URL(req.url, origin ?? `http://${req.headers.host}`), { method: req.method, headers: req.headers, body: ['GET', 'HEAD'].includes(req.method) ? undefined : body }));
      reply(r.status, Object.fromEntries(r.headers), Buffer.from(await r.arrayBuffer()));
    } catch {
      if (!res.headersSent && !req.destroyed) fail(400, 'That is not a request this connector understands.');
    }
  });
  server.requestTimeout = 15e3;
  server.headersTimeout = 10e3;

  const tidy = async () => {
    for (const id of await store.phones()) await handle.tidy(id);
  };
  const timer = setInterval(() => tidy().catch((e) => console.error(`connector: clean-up ${e.code ?? e.name}`)), 3600e3);
  timer.unref();
  server.on('close', () => clearInterval(timer));
  return { server, tidy };
}
