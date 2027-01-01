// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0
import { bindings, defineConfig, exports } from 'cf/config';
import * as entrypoint from './src/worker.js' with { type: 'cf-worker' };

export default defineConfig({
  worker: {
    name: 'atrium-agent-connector',
    entrypoint,
    compatibilityDate: '2026-12-01',
    workersDev: true,
    // Off on purpose: an agent's address is its key, and request logs would keep it.
    observability: { enabled: false },
    env: {
      CALLS: bindings.rateLimit({ namespace: '8790', simple: { limit: 120, period: 60 } }),
    },
    exports: { Phone: exports.durableObject({ storage: 'sqlite' }) },
  },
});
