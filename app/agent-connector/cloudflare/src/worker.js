// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

// The same connector on Cloudflare. Each phone gets a Durable Object of its own: one place that holds its entry,
// answers its calls in order, and wakes up by itself to delete what is past its time.
import { DurableObject } from 'cloudflare:workers';
import { createConnector, phoneOf } from '../../src/connector.js';

const json = (status, error) => Response.json({ error }, { status, headers: { 'cache-control': 'no-store' } });
const front = createConnector({ get: async () => undefined, set: async () => {}, delete: async () => {} });

export class Phone extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    const store = ctx.storage;
    this.handle = createConnector({
      get: (key) => store.get(key),
      set: (key, value) => store.put(key, value),
      delete: () => store.deleteAll(),
    });
  }

  async fetch(req) {
    const id = await phoneOf(req);
    const answer = await this.handle(req);
    await this.plan(id);
    return answer;
  }

  async alarm() {
    const [key] = (await this.ctx.storage.list({ prefix: 'box:', limit: 1 })).keys();
    if (key) await this.plan(key.slice(4));
  }

  /** Clean up now, and set the alarm for the next time something runs out. */
  async plan(id) {
    const next = await this.handle.tidy(id);
    if (next === null) await this.ctx.storage.deleteAlarm();
    else await this.ctx.storage.setAlarm(next);
  }
}

export default {
  async fetch(req, env, ctx) {
    try {
      const { success } = await env.CALLS.limit({ key: req.headers.get('cf-connecting-ip') ?? 'local' });
      if (!success) return json(429, 'Too many calls. Wait a minute.');
      const id = await phoneOf(req);
      return id ? await ctx.exports.Phone.getByName(id).fetch(req) : await front(req);
    } catch {
      return json(500, 'Something went wrong here. Try again.');
    }
  },
};
