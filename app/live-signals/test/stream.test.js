// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0
// firmware_packets.json holds packets made by the pod's own code (gatt_atrium.c, vibcap.c), built for this computer.
const test = require('node:test');
const assert = require('node:assert/strict');
const A = require('../stream.js');
const packets = require('./firmware_packets.json').map((p) => ({ char: p.char, bytes: Uint8Array.from(Buffer.from(p.hex, 'hex')) }));
const of = (char) => packets.filter((p) => p.char === char).map((p) => A.decode(p.char, p.bytes));

test('light: everyday mode, one colour, with a replaced sample', () => {
  const p = of(A.LIGHT)[0];
  assert.deepEqual([p.rate_hz, p.mode, p.sequence, p.uptime_ms], [25, 1, 65534, 100000 - 15 * 40]);
  assert.deepEqual(p.samples.map((s) => s.value), Array.from({ length: 16 }, (_, i) => 90000 + i * 111));
  assert.deepEqual([p.samples[5].slot, p.samples[5].tag], [1, 0x0d]);
});

test('light: fast mode, four slots split over packets, full 19-bit range', () => {
  const all = of(A.LIGHT).slice(1).flatMap((p) => p.samples), slot = (n) => all.filter((s) => s.slot === n).map((s) => s.value);
  const n = Array.from({ length: 32 }, (_, i) => i);
  assert.deepEqual(slot(1), n.map((i) => 524287 - i));
  assert.deepEqual(slot(2), n);
  assert.deepEqual(slot(3), n.map((i) => 262144 + i));
  assert.deepEqual(slot(4), n.map((i) => i * 7));
});

test('motion: both ways of writing the rate, and the ends of the range', () => {
  const [a, b] = of(A.MOTION);
  assert.deepEqual([a.rate_hz, b.rate_hz, b.uptime_ms], [15, 120, 4294967000]);
  assert.deepEqual([a.samples.length, a.samples[0], a.samples[11]], [12, [-1000, 32767, -32768], [-989, 32756, -32757]]);
});

test('gyroscope: like motion, in degrees a second', () => {
  const [a, b] = of(A.GYRO);
  assert.deepEqual([a.kind, a.rate_hz, b.rate_hz, b.uptime_ms, a.samples.length], ['gyro', 15, 120, 777000, 12]);
  assert.deepEqual([a.samples[0], a.samples[11]], [[1000, -32768, 32767], [989, -32757, 32756]]);
  assert.deepEqual(A.message(a, 1).dps[0], [35, -1146.88, 1146.845]);
  assert.equal(of(A.MOTION).every((p) => p.kind === 'motion'), true);
  const file = Buffer.concat([A.MAGIC, A.record(A.GYRO, packets.find((p) => p.char === A.GYRO).bytes, 1798761600000)]);
  const [head, row] = A.tables(new Uint8Array(file)).gyro.join('').split('\n');
  assert.equal(head, 'phone_rx_utc,phone_rx_ms,pod_uptime_ms,sequence,x_dps,y_dps,z_dps,rate_hz');
  assert.equal(row, '2027-01-01T00:00:00.000Z,1798761600000,123460.0,0,35.000,-1146.880,1146.845,15');
});

test('bone: every sample in order, and the gap is marked', () => {
  const ps = of(A.BONE), got = ps.flatMap((p) => p.samples);
  assert.ok(got.length > 300);
  assert.deepEqual(got, got.map((_, k) => ((k * 977) % 65536) - 32768));
  let next = 0;
  for (const p of ps) { assert.equal(p.index, next); next += p.samples.length; assert.equal(p.rate_hz, 3840); }
  assert.equal(ps.filter((p) => p.gap).length, 1);
});

test('lost packets are counted across the wrap, and a restart is not a loss', () => {
  const m = new A.Missed();
  for (const s of [65533, 65534, 0, 1, 5, 2]) m.add(s);
  assert.equal(m.count, 1 + 3);
});

test('a recording reads back, also when it was cut off', () => {
  const file = Buffer.concat([A.MAGIC, ...packets.map((p, i) => A.record(p.char, p.bytes, 1798761600000 + i))]);
  const back = [...A.read(new Uint8Array(file))];
  assert.deepEqual(back.map((r) => [r.char, r.rxMs, Buffer.from(r.bytes).toString('hex')]), packets.map((p, i) => [p.char, 1798761600000 + i, Buffer.from(p.bytes).toString('hex')]));
  assert.equal([...A.read(new Uint8Array(file.subarray(0, file.length - 1)))].length, packets.length - 1);
  assert.throws(() => [...A.read(new Uint8Array([1, 2, 3, 4]))], /Not an Atrium recording/);
});

test('cut-short and unknown packets are ignored', () => {
  assert.equal(A.decode(A.LIGHT, new Uint8Array(7)), null);
  assert.equal(A.decode(A.BONE, new Uint8Array(13)), null);
  assert.equal(A.decode(0x0203, new Uint8Array(40)), null);
});
