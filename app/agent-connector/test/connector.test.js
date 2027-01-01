// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createConnector, memoryStore, PHONE_TTL, phoneOf, SHARE_TTL } from '../src/connector.js';

const A = 'a'.repeat(64);
const B = 'b'.repeat(64);
function setup() {
  let t = Date.parse('2026-11-06T17:25:00+05:30');
  const store = memoryStore();
  const h = createConnector(store, { now: () => t });
  const app = async (method, path, body, secret = A) => {
    const r = await h(new Request('https://c.test' + path, { method, headers: secret ? { authorization: `Bearer ${secret}` } : {}, body: body && JSON.stringify(body) }));
    return { status: r.status, body: await r.json() };
  };
  const rpc = async (address, method, params, id = 1) => {
    const r = await h(new Request(address, { method: 'POST', body: JSON.stringify({ jsonrpc: '2.0', id, method, params }) }));
    const text = await r.text();
    return { status: r.status, body: text ? JSON.parse(text) : null };
  };
  return { store, h, app, rpc, pass: (ms) => (t += ms), now: () => t };
}
const connected = async (s, name = 'Grok Bot') => {
  await s.app('PUT', '/v1/share', { share: { sleep: { score: 84 } } });
  return (await s.app('POST', '/v1/agents', { name })).body;
};

test('an agent connects, lists the tools and reads only what was shared', async () => {
  const s = setup();
  const { address } = await connected(s);
  const init = await s.rpc(address, 'initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'x', version: '1' } });
  assert.equal(init.body.result.protocolVersion, '2025-06-18');
  assert.equal((await s.h(new Request(address, { method: 'POST', body: '{"jsonrpc":"2.0","method":"notifications/initialized"}' }))).status, 202);
  assert.deepEqual((await s.rpc(address, 'tools/list')).body.result.tools.map((t) => t.name), ['read_day', 'ask_reminder', 'ask_log']);
  const read = (await s.rpc(address, 'tools/call', { name: 'read_day', arguments: {} })).body.result;
  assert.equal(read.structuredContent.sleep.score, 84);
  assert.equal(read.structuredContent.heart, undefined);
  const st = (await s.app('GET', '/v1/state')).body;
  assert.equal(st.agents[0].lastRead, s.now());
  assert.equal(st.log[0].text, 'Grok Bot read your day');
});

test('a change waits for the person; only their app can answer', async () => {
  const s = setup();
  const { address } = await connected(s);
  const r = await s.rpc(address, 'tools/call', { name: 'ask_reminder', arguments: { text: 'Wind down', at: '2026-11-06T22:30:00+05:30' } });
  assert.match(r.body.result.content[0].text, /not done yet/);
  const [q] = (await s.app('GET', '/v1/state')).body.requests;
  assert.equal(q.at, Date.parse('2026-11-06T22:30:00+05:30'));
  assert.equal((await s.app('POST', `/v1/requests/${q.id}`, { allow: true }, B)).status, 404);
  assert.equal((await s.app('POST', `/v1/requests/${q.id}`, { allow: true })).status, 200);
  assert.equal((await s.app('GET', '/v1/state')).body.requests.length, 0);
});

test('bad requests from an agent are refused, not stored', async () => {
  const s = setup();
  const { address } = await connected(s);
  for (const [name, args] of [
    ['ask_reminder', { text: 'x', at: '2020-01-01T00:00:00Z' }],
    ['ask_reminder', { text: '', at: '2027-01-01T00:00:00Z' }],
    ['ask_reminder', undefined],
    ['ask_log', { kind: 'diagnosis', text: 'x' }],
    ['ask_log', { kind: 'note', text: 'y'.repeat(141) }],
  ]) assert.equal((await s.rpc(address, 'tools/call', { name, arguments: args })).body.result.isError, true, `${name} ${JSON.stringify(args)}`);
  assert.equal((await s.app('GET', '/v1/state')).body.requests.length, 0);
  assert.equal((await s.rpc(address, 'tools/call', { name: 'delete_all' })).body.error.code, -32602);
  assert.equal((await s.rpc(address, 'nope')).body.error.code, -32601);
  for (let i = 0; i < 25; i++) await s.rpc(address, 'tools/call', { name: 'ask_log', arguments: { kind: 'note', text: `n${i}` } });
  assert.equal((await s.app('GET', '/v1/state')).body.requests.length, 20);
});

test('disconnecting ends access at once; deleting leaves nothing', async () => {
  const s = setup();
  const one = await connected(s);
  const two = (await s.app('POST', '/v1/agents', { name: 'Claude Duet' })).body;
  await s.app('DELETE', `/v1/agents/${one.id}`);
  assert.equal((await s.rpc(one.address, 'tools/list')).status, 404);
  assert.equal((await s.rpc(two.address, 'tools/list')).status, 200);
  await s.app('DELETE', '/v1/box');
  assert.equal((await s.rpc(two.address, 'tools/list')).status, 404);
  assert.deepEqual(s.store.keys(), []);
});

test('a copy that is not refreshed for two days is gone', async () => {
  const s = setup();
  const { address } = await connected(s);
  s.pass(SHARE_TTL + 1);
  assert.equal((await s.rpc(address, 'tools/call', { name: 'read_day' })).body.result.isError, true);
  assert.ok(!s.store.dump().includes('"score"'));
});

test('strangers get nothing, keys are never stored, and errors are JSON', async () => {
  const s = setup();
  const { address } = await connected(s);
  const key = address.split('/')[4].slice(32);
  assert.ok(!s.store.dump().includes(key) && !s.store.dump().includes(A));
  assert.equal((await s.app('GET', '/v1/state', undefined, null)).status, 401);
  assert.deepEqual((await s.app('GET', '/v1/state', undefined, B)).body.agents, []);
  assert.equal((await s.rpc(`${address.slice(0, -68)}${'0'.repeat(64)}/mcp`, 'tools/list')).status, 404);
  const bad = await s.h(new Request('https://c.test/v1/share', { method: 'PUT', headers: { authorization: `Bearer ${A}` }, body: '<html>' }));
  assert.equal(bad.status, 400);
  assert.equal(typeof (await bad.json()).error, 'string');
  const broken = createConnector({ get: async () => { throw new Error('disk'); } });
  const r = await broken(new Request('https://c.test/v1/state', { headers: { authorization: `Bearer ${A}` } }));
  assert.equal(r.status, 500);
  assert.equal(typeof (await r.json()).error, 'string');
});

test('two calls at the same moment both count', async () => {
  const s = setup();
  // A store as slow as a real one, so the calls overlap.
  const wait = () => new Promise((r) => setTimeout(r, 5));
  const slow = { ...s.store, get: async (k) => (await wait(), s.store.get(k)), set: async (k, v) => (await wait(), s.store.set(k, v)) };
  const h = createConnector(slow, { now: s.now });
  const add = (name) => h(new Request('https://c.test/v1/agents', { method: 'POST', headers: { authorization: `Bearer ${A}` }, body: JSON.stringify({ name }) }));
  await Promise.all(['Grok Bot', 'Claude Duet', 'Dots'].map(add));
  assert.equal((await s.app('GET', '/v1/state')).body.agents.length, 3);
});

test('the clean-up deletes an old copy by itself, and later the whole phone', async () => {
  const s = setup();
  const { address } = await connected(s);
  const id = await phoneOf(new Request(address));
  assert.equal(await phoneOf(new Request('https://c.test/v1/state', { headers: { authorization: `Bearer ${A}` } })), id);
  assert.equal(await s.h.tidy(id), s.now() + SHARE_TTL + 1000);
  s.pass(SHARE_TTL + 1000);
  await s.h.tidy(id);
  assert.ok(!s.store.dump().includes('"score"'));
  s.pass(PHONE_TTL);
  assert.equal(await s.h.tidy(id), null);
  assert.deepEqual(s.store.keys(), []);
});

test('a phone that keeps calling is kept', async () => {
  const s = setup();
  await connected(s);
  for (let i = 0; i < 5; i++) {
    s.pass(PHONE_TTL / 2);
    assert.equal((await s.app('GET', '/v1/state')).body.agents.length, 1);
  }
});

test('too much data, a full connector and an unknown protocol version are refused', async () => {
  const s = setup();
  const { address } = await connected(s);
  assert.equal((await s.app('PUT', '/v1/share', { share: { x: 'y'.repeat(70000) } })).status, 413);
  const r = await s.h(new Request(address, { method: 'POST', headers: { 'mcp-protocol-version': '1999-01-01' }, body: '{"jsonrpc":"2.0","id":1,"method":"ping"}' }));
  assert.equal(r.status, 400);
  const full = createConnector(memoryStore(), { mayAdd: async () => false });
  const no = await full(new Request('https://c.test/v1/share', { method: 'PUT', headers: { authorization: `Bearer ${A}` }, body: '{"share":{}}' }));
  assert.equal(no.status, 503);
});
