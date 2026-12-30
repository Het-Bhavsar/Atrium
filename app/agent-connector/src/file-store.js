// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

// One small JSON file per phone, readable by this user only. Enough for a household or a few hundred phones.
import { mkdir, readdir, readFile, rename, rm, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

export async function fileStore(dir) {
  await mkdir(dir, { recursive: true, mode: 0o700 });
  const file = (key) => {
    const id = /^box:([0-9a-f]{32})$/.exec(key)?.[1];
    if (!id) throw new Error('not a store key');
    return join(dir, `${id}.json`);
  };
  return {
    async get(key) {
      try {
        return JSON.parse(await readFile(file(key), 'utf8'));
      } catch (e) {
        if (e.code === 'ENOENT') return undefined;
        throw e;
      }
    },
    // Written beside it and moved into place, so a power cut leaves the old file or the new one, never half of one.
    async set(key, value) {
      const f = file(key);
      await writeFile(`${f}.new`, JSON.stringify(value), { mode: 0o600 });
      await rename(`${f}.new`, f);
    },
    delete: (key) => rm(file(key), { force: true }),
    phones: async () => (await readdir(dir)).map((f) => /^([0-9a-f]{32})\.json$/.exec(f)?.[1]).filter(Boolean),
  };
}
