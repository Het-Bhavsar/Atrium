// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

// Runs the connector on this machine only (127.0.0.1), for development. Everything is in memory.
import { createServer } from 'node:http';
import { createConnector, memoryStore } from './connector.js';

const port = Number(process.env.PORT ?? 8790);
const handle = createConnector(memoryStore());
createServer(async (req, res) => {
  const chunks = [];
  for await (const c of req) chunks.push(c);
  const r = await handle(
    new Request(`http://${req.headers.host}${req.url}`, { method: req.method, headers: req.headers, body: ['GET', 'HEAD'].includes(req.method) ? undefined : Buffer.concat(chunks) }),
  );
  res.writeHead(r.status, Object.fromEntries(r.headers));
  res.end(Buffer.from(await r.arrayBuffer()));
}).listen(port, '127.0.0.1', () => console.log(`Atrium agent connector on http://127.0.0.1:${port}`));
