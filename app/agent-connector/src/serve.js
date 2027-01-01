// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

// Starts the connector. Settings come from the environment; README.md lists them.
import { fileStore } from './file-store.js';
import { connectorServer } from './server.js';

const env = process.env;
const port = Number(env.PORT || 8790);
const host = env.HOST || '127.0.0.1';
const dir = env.DATA_DIR || './data';
let origin;
if (env.PUBLIC_URL) {
  const u = new URL(env.PUBLIC_URL);
  const local = ['localhost', '127.0.0.1'].includes(u.hostname);
  if (u.protocol !== 'https:' && !local) {
    console.error('PUBLIC_URL must start with https:// . Health readings must not travel in the clear.');
    process.exit(1);
  }
  origin = u.origin;
}

const { server, tidy } = connectorServer(await fileStore(dir), {
  origin,
  perMinute: Number(env.CALLS_PER_MINUTE || 120),
  maxPhones: Number(env.MAX_PHONES || 1000),
  trustProxy: env.TRUST_PROXY === '1',
});
await tidy();
server.listen(port, host, () => console.log(`Atrium agent connector on http://${host}:${port}, public address ${origin ?? 'not set (this machine only)'}`));
for (const s of ['SIGINT', 'SIGTERM']) process.on(s, () => server.close(() => process.exit(0)));
