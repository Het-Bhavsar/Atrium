// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

// The real server on a real port with real files.
import assert from 'node:assert/strict';
import { mkdtemp, readdir, readFile, rm, stat } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileStore } from '../src/file-store.js';
import { connectorServer, limiter } from '../src/server.js';

const A = 'a'.repeat(64);
async function up(t, options, dir) {
  dir ??= await mkdtemp(join(tmpdir(), 'connector-'));
  const { server } = connectorServer(await fileStore(dir), options);
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  t.after(async () => {
    server.closeAllConnections();
    server.close();
    await rm(dir, { recursive: true, force: true });
  });
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = async (method, path, body, secret = A) => {
    const r = await fetch(base + path, { method, headers: { authorization: `Bearer ${secret}` }, body: body && JSON.stringify(body) });
    return { status: r.status, body: await r.json() };
  };
  return { base, call, dir };
}

test('what a phone shared survives a restart, in a file only this user can read', async (t) => {
  const one = await up(t, { origin: 'https://agents.example' });
  await one.call('PUT', '/v1/share', { share: { sleep: { score: 84 } } });
  const { address } = (await one.call('POST', '/v1/agents', { name: 'Grok Bot' })).body;
  assert.match(address, /^https:\/\/agents\.example\/a\/[0-9a-f]{96}\/mcp$/, 'the public address, not the local one');
  const [f] = await readdir(one.dir);
  assert.equal((await stat(join(one.dir, f))).mode & 0o777, 0o600);
  assert.ok(!(await readFile(join(one.dir, f), 'utf8')).includes(address.split('/')[4].slice(32)));

  const two = await up(t, {}, one.dir);
  const r = await fetch(two.base + new URL(address).pathname, { method: 'POST', body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/call', params: { name: 'read_day', arguments: {} } }) });
  assert.equal((await r.json()).result.structuredContent.sleep.score, 84);
  await two.call('DELETE', '/v1/box');
  assert.deepEqual(await readdir(one.dir), []);
});

test('the server answers trouble in JSON: too big, too many, full, nonsense', async (t) => {
  const s = await up(t, { perMinute: 5, maxPhones: 1 });
  assert.equal((await s.call('PUT', '/v1/share', { share: {} })).status, 200);
  assert.equal((await s.call('PUT', '/v1/share', { share: {} }, 'b'.repeat(64))).status, 503);
  const big = await s.call('PUT', '/v1/share', { share: { x: 'y'.repeat(200000) } });
  assert.deepEqual([big.status, typeof big.body.error], [413, 'string']);
  assert.equal((await s.call('GET', '/nope')).status, 404);
  assert.equal((await s.call('GET', '/v1/state')).status, 200, 'still fine after the refused one');
  const many = await s.call('GET', '/v1/state');
  assert.deepEqual([many.status, typeof many.body.error], [429, 'string']);
  assert.equal((await fetch(`${s.base}/health`)).status, 200, 'the health check is never limited');
});

test('the limit starts again each minute', () => {
  let t = 0;
  const ok = limiter(2, () => t);
  assert.deepEqual([ok('x'), ok('x'), ok('x'), ok('y')], [true, true, false, true]);
  t = 60e3;
  assert.ok(ok('x'));
});
