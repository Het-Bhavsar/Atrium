// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

// The one online piece of Atrium, and only for people who connect an agent. A phone can't be reached from the
// internet, so the app puts a copy of what the person switched on here, and their agent reads it over the Model Context
// Protocol (Streamable HTTP). An agent can ask for a change; only the person's own app can say yes.
//
// Web-standard Request/Response and Web Crypto only, no dependencies. `store` is { get, set, delete }, all async.

const HOUR = 3600e3;
/** A copy the app has not refreshed for this long is gone. */
export const SHARE_TTL = 48 * HOUR;
const MAX_BODY = 256 * 1024;
const MAX_AGENTS = 10;
const MAX_WAITING = 20;
const MAX_LOG = 100;
const VERSIONS = ['2025-11-25', '2025-06-18', '2025-03-26'];
const KINDS = ['note', 'meal', 'medicine', 'symptom', 'drink'];

const hex = (b) => [...new Uint8Array(b)].map((x) => x.toString(16).padStart(2, '0')).join('');
const sha = async (s) => hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)));
const random = (n) => hex(crypto.getRandomValues(new Uint8Array(n)));

class Refused extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const json = (body, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json', 'cache-control': 'no-store' } });

async function readJson(req) {
  const text = await req.text();
  if (text.length > MAX_BODY) throw new Refused(413, 'Too much data.');
  try {
    return JSON.parse(text || '{}');
  } catch {
    throw new Refused(400, 'The body is not JSON.');
  }
}

const TOOLS = [
  {
    name: 'read_day',
    title: 'Read the day',
    description:
      "The person's latest readings from their Atrium pod: only the parts they chose to share (sleep, heart, workouts, day log). Wellness readings, not a medical measurement.",
    inputSchema: { type: 'object', properties: {}, additionalProperties: false },
    annotations: { readOnlyHint: true, openWorldHint: false },
  },
  {
    name: 'ask_reminder',
    title: 'Ask to set a reminder',
    description: "Asks the person to add a reminder on their phone. Nothing is set until they allow it in the Atrium app. Returns that it is waiting, not that it is done.",
    inputSchema: {
      type: 'object',
      properties: { text: { type: 'string', maxLength: 140, description: 'What to remind them of' }, at: { type: 'string', description: 'When, ISO 8601 with offset, e.g. 2026-11-06T22:30:00+05:30' } },
      required: ['text', 'at'],
      additionalProperties: false,
    },
    annotations: { readOnlyHint: false, destructiveHint: false, openWorldHint: false },
  },
  {
    name: 'ask_log',
    title: 'Ask to log something',
    description: "Asks the person to add a line to their day log. Nothing is saved until they allow it in the Atrium app.",
    inputSchema: {
      type: 'object',
      properties: { kind: { type: 'string', enum: KINDS }, text: { type: 'string', maxLength: 140 } },
      required: ['kind', 'text'],
      additionalProperties: false,
    },
    annotations: { readOnlyHint: false, destructiveHint: false, openWorldHint: false },
  },
];

export function createConnector(store, { now = () => Date.now() } = {}) {
  const load = async (id) => {
    const box = await store.get(`box:${id}`);
    if (box?.share && now() - box.sharedAt > SHARE_TTL) {
      box.share = null;
      await store.set(`box:${id}`, box);
    }
    return box;
  };
  const save = (box) => store.set(`box:${box.id}`, box);
  const note = (box, text) => {
    box.log.unshift({ text, at: now() });
    box.log.length = Math.min(box.log.length, MAX_LOG);
  };

  // ---- the person's app: the secret it made on first use is the only key to its box ----
  async function app(req, path) {
    const secret = /^Bearer ([0-9a-f]{64})$/.exec(req.headers.get('authorization') ?? '')?.[1];
    if (!secret) throw new Refused(401, 'This phone is not known here.');
    const id = await sha(secret);
    const box = (await load(id)) ?? { id, share: null, sharedAt: 0, agents: {}, requests: [], log: [] };
    const route = `${req.method} ${path}`;
    let m;
    if (route === 'PUT /v1/share') {
      const { share } = await readJson(req);
      if (typeof share !== 'object' || share === null || Array.isArray(share)) throw new Refused(400, 'Nothing to share.');
      box.share = share;
      box.sharedAt = now();
      await save(box);
      return json({ ok: true });
    }
    if (route === 'GET /v1/state') {
      return json({
        agents: Object.entries(box.agents).map(([aid, a]) => ({ id: aid, name: a.name, lastRead: a.lastRead })),
        requests: box.requests,
        log: box.log,
        sharedAt: box.share ? box.sharedAt : null,
      });
    }
    if (route === 'POST /v1/agents') {
      const { name } = await readJson(req);
      if (typeof name !== 'string' || !name.trim() || name.length > 40) throw new Refused(400, 'The agent needs a name.');
      if (Object.keys(box.agents).length >= MAX_AGENTS) throw new Refused(409, 'Ten agents is the most. Disconnect one first.');
      const aid = random(8);
      const key = random(32);
      const keyHash = await sha(key);
      box.agents[aid] = { name: name.trim(), keyHash, lastRead: null };
      note(box, `You connected ${name.trim()}`);
      await store.set(`key:${keyHash}`, { box: id, agent: aid });
      await save(box);
      return json({ id: aid, address: `${new URL(req.url).origin}/a/${key}/mcp` });
    }
    if ((m = /^DELETE \/v1\/agents\/([0-9a-f]{16})$/.exec(route))) {
      const a = box.agents[m[1]];
      if (a) {
        await store.delete(`key:${a.keyHash}`);
        delete box.agents[m[1]];
        box.requests = box.requests.filter((r) => r.agentId !== m[1]);
        note(box, `You disconnected ${a.name}`);
        await save(box);
      }
      return json({ ok: true });
    }
    if ((m = /^POST \/v1\/requests\/([0-9a-f]{16})$/.exec(route))) {
      const { allow } = await readJson(req);
      const r = box.requests.find((x) => x.id === m[1]);
      if (!r) throw new Refused(404, 'That request is no longer waiting.');
      box.requests = box.requests.filter((x) => x !== r);
      note(box, `${allow === true ? 'You allowed' : 'You said no to'} ${r.agent}: ${r.text}`);
      await save(box);
      return json({ ok: true });
    }
    if (route === 'DELETE /v1/box') {
      for (const a of Object.values(box.agents)) await store.delete(`key:${a.keyHash}`);
      await store.delete(`box:${id}`);
      return json({ ok: true });
    }
    throw new Refused(404, 'Nothing here.');
  }

  // ---- the agent: the unguessable address it was given is its key ----
  async function call(box, agentId, name, args) {
    const agent = box.agents[agentId];
    const say = (text, isError = false) => ({ content: [{ type: 'text', text }], isError });
    if (name === 'read_day') {
      if (!box.share) return say('Nothing is shared right now. The Atrium app has not sent an update in the last two days, or sharing is off.', true);
      agent.lastRead = now();
      note(box, `${agent.name} read your day`);
      await save(box);
      const body = { updated: new Date(box.sharedAt).toISOString(), ...box.share, note: 'Wellness readings, not a medical measurement.' };
      return { ...say(JSON.stringify(body)), structuredContent: body };
    }
    if (name !== 'ask_reminder' && name !== 'ask_log') throw { code: -32602, message: `No tool named ${name}` };
    const text = typeof args?.text === 'string' ? args.text.trim() : '';
    if (!text || text.length > 140) return say('The text must be 1 to 140 characters.', true);
    const r = { id: random(8), agentId, agent: agent.name, kind: name === 'ask_log' ? 'log' : 'reminder', text, asked: now() };
    if (name === 'ask_reminder') {
      const at = Date.parse(args.at);
      if (!Number.isFinite(at) || at <= now()) return say('"at" must be a time in the future, ISO 8601 with an offset.', true);
      r.at = at;
    } else {
      if (!KINDS.includes(args.kind)) return say(`"kind" must be one of ${KINDS.join(', ')}.`, true);
      r.entry = args.kind;
    }
    if (box.requests.length >= MAX_WAITING) return say('Too many requests are waiting for an answer already.', true);
    box.requests.push(r);
    note(box, `${agent.name} asked: ${text}`);
    await save(box);
    return say('Asked. It is waiting for the person to allow it in the Atrium app; it is not done yet.');
  }

  async function mcp(req, key) {
    const at = await store.get(`key:${await sha(key)}`);
    const box = at && (await load(at.box));
    if (!box?.agents[at.agent]) throw new Refused(404, 'This address is not connected.');
    if (req.method !== 'POST') return new Response(null, { status: 405, headers: { allow: 'POST' } });
    const msg = await readJson(req);
    if (Array.isArray(msg) || msg?.jsonrpc !== '2.0' || typeof msg.method !== 'string') {
      return json({ jsonrpc: '2.0', id: null, error: { code: -32600, message: 'Not a JSON-RPC request' } }, 400);
    }
    if (msg.id === undefined) return new Response(null, { status: 202 });
    const answer = (result) => json({ jsonrpc: '2.0', id: msg.id, result });
    try {
      switch (msg.method) {
        case 'initialize':
          return answer({
            protocolVersion: VERSIONS.includes(msg.params?.protocolVersion) ? msg.params.protocolVersion : VERSIONS[0],
            capabilities: { tools: {} },
            serverInfo: { name: 'atrium', title: 'Atrium', version: '0.1.0' },
            instructions: "Readings from the person's Atrium pod. Read before answering about their sleep, heart or training. Changes need their yes in the app. Not for diagnosis.",
          });
        case 'ping':
          return answer({});
        case 'tools/list':
          return answer({ tools: TOOLS });
        case 'tools/call':
          return answer(await call(box, at.agent, msg.params?.name, msg.params?.arguments));
        default:
          throw { code: -32601, message: `Unknown method ${msg.method}` };
      }
    } catch (e) {
      if (e instanceof Refused || typeof e?.code !== 'number') throw e;
      return json({ jsonrpc: '2.0', id: msg.id, error: { code: e.code, message: e.message } });
    }
  }

  return async function handle(req) {
    try {
      const path = new URL(req.url).pathname;
      const agent = /^\/a\/([0-9a-f]{64})\/mcp$/.exec(path);
      if (agent) return await mcp(req, agent[1]);
      if (path.startsWith('/v1/')) return await app(req, path);
      if (path === '/health') return json({ ok: true });
      return json({ error: 'Nothing here.' }, 404);
    } catch (e) {
      if (e instanceof Refused) return json({ error: e.message }, e.status);
      return json({ error: 'Something went wrong here. Try again.' }, 500);
    }
  };
}

/** For tests and one machine: forgets everything when it stops. */
export function memoryStore() {
  const m = new Map();
  return {
    get: async (k) => (m.has(k) ? structuredClone(m.get(k)) : undefined),
    set: async (k, v) => void m.set(k, structuredClone(v)),
    delete: async (k) => void m.delete(k),
    keys: () => [...m.keys()],
    dump: () => JSON.stringify([...m]),
  };
}
