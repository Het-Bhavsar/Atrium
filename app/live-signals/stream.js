// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0
//
// The pod's raw signals: packets in (docs/ble_gatt.md 4.2 and 4.4), samples and files out. No dependencies. Works as a
// plain script in a page and as a module in Node. The recording (.bin) and the tables match the phone app's.
(function (root, make) {
  if (typeof module === 'object' && module.exports) module.exports = make();
  else root.AtriumStream = make();
})(this, function () {
  'use strict';
  const uuid = (n) => '8f2a' + n.toString(16).padStart(4, '0') + '-4c46-4154-5249-554d2e706f64';
  const LIGHT = 0x0202, MOTION = 0x0204, BONE = 0x0207, GYRO = 0x0208;
  const SLOTS = ['', 'green', 'ir', 'red', 'ambient'];
  const MG_PER_COUNT = 0.061; // +-2 g
  const DPS_PER_COUNT = 0.035; // +-1000 degrees a second

  const view = (b) => new DataView(b.buffer, b.byteOffset, b.byteLength);

  // One notification, or null if it is not one of the four or is cut short.
  function decode(char, b) {
    const v = view(b);
    if (char === LIGHT && b.length >= 8) {
      const p = { kind: 'light', sequence: v.getUint16(0, true), rate_hz: b[2], mode: b[3], uptime_ms: v.getUint32(4, true), samples: [] };
      const seen = [0, 0, 0, 0, 0];
      for (let o = 8; o + 3 <= b.length; o += 3) {
        const tag = b[o] >> 3; // big-endian: 5 tag bits, then a 19-bit value
        const slot = tag >= 1 && tag <= 4 ? tag : tag >= 0x0d && tag <= 0x0f ? tag - 0x0c : 0;
        if (slot) p.samples.push({ slot, index: seen[slot]++, tag, value: ((b[o] & 7) << 16) | (b[o + 1] << 8) | b[o + 2] });
      }
      return p;
    }
    if ((char === MOTION || char === GYRO) && b.length >= 8) {
      const r = v.getUint16(2, true); // mHz, or 10 mHz steps when bit 15 is set
      const p = { kind: char === GYRO ? 'gyro' : 'motion', sequence: v.getUint16(0, true), rate_hz: r & 0x8000 ? (r & 0x7fff) / 100 : r / 1000, uptime_ms: v.getUint32(4, true), samples: [] };
      for (let o = 8; o + 6 <= b.length; o += 6) p.samples.push([v.getInt16(o, true), v.getInt16(o + 2, true), v.getInt16(o + 4, true)]);
      return p;
    }
    if (char === BONE && b.length >= 14) {
      const p = { kind: 'bone', sequence: v.getUint16(0, true), rate_hz: v.getUint16(2, true), uptime_ms: v.getUint32(4, true), index: v.getUint32(8, true), mode: b[12], gap: !!(b[13] & 1), samples: [] };
      for (let o = 14; o + 2 <= b.length; o += 2) p.samples.push(v.getInt16(o, true));
      return p;
    }
    return null;
  }

  // Packets lost on the way, from the 16-bit sequence numbers.
  class Missed {
    constructor() { this.last = null; this.count = 0; }
    add(seq) {
      if (this.last !== null) {
        const step = (seq - this.last) & 0xffff;
        if (step > 1 && step < 0x8000) this.count += step - 1;
      }
      this.last = seq;
    }
  }

  // ---- the recording: "ARW1", then per packet u16 characteristic, i64 receive time (Unix ms), u16 length, the bytes
  const MAGIC = new Uint8Array([0x41, 0x52, 0x57, 0x31]);
  function record(char, b, rxMs) {
    const out = new Uint8Array(12 + b.length), v = view(out);
    v.setUint16(0, char, true);
    v.setBigInt64(2, BigInt(rxMs), true);
    v.setUint16(10, b.length, true);
    out.set(b, 12);
    return out;
  }
  function* read(file) {
    if (file.length < 4 || MAGIC.some((m, i) => file[i] !== m)) throw new Error('Not an Atrium recording');
    const v = view(file);
    for (let o = 4; o + 12 <= file.length;) {
      const n = v.getUint16(o + 10, true);
      if (o + 12 + n > file.length) return; // cut off while being written
      yield { char: v.getUint16(o, true), rxMs: Number(v.getBigInt64(o + 2, true)), bytes: file.subarray(o + 12, o + 12 + n) };
      o += 12 + n;
    }
  }

  // ---- tables, one row per sample; the column names are the phone app's
  const HEAD = {
    light: 'phone_rx_utc,phone_rx_ms,pod_uptime_ms,sequence,slot,tag,picket_fence,value,mode,rate_hz\n',
    motion: 'phone_rx_utc,phone_rx_ms,pod_uptime_ms,sequence,x_mg,y_mg,z_mg,rate_hz\n',
    gyro: 'phone_rx_utc,phone_rx_ms,pod_uptime_ms,sequence,x_dps,y_dps,z_dps,rate_hz\n',
    bone: 'phone_rx_ms,pod_uptime_ms,sample_index,gap_before,skin_normal_mg\n',
  };
  function rows(p, rxMs) {
    const dt = p.rate_hz ? 1000 / p.rate_hz : 0;
    if (p.kind === 'bone') {
      return p.samples.map((s, i) => `${rxMs},${(p.uptime_ms + i * dt).toFixed(2)},${p.index + i},${i === 0 && p.gap ? 1 : 0},${(s * MG_PER_COUNT).toFixed(2)}\n`).join('');
    }
    const at = `${new Date(rxMs).toISOString()},${rxMs},`;
    if (p.kind === 'light') {
      return p.samples.map((s) => `${at}${(p.uptime_ms + s.index * dt).toFixed(1)},${p.sequence},${SLOTS[s.slot]},0x${s.tag.toString(16).padStart(2, '0')},${s.tag > 4 ? 1 : 0},${s.value},${p.mode},${p.rate_hz}\n`).join('');
    }
    return p.samples.map((s, i) => `${at}${(p.uptime_ms + i * dt).toFixed(1)},${p.sequence},${(p.kind === 'gyro' ? s.map((v) => (v * DPS_PER_COUNT).toFixed(3)) : s).join(',')},${p.rate_hz}\n`).join('');
  }
  // {light, motion, gyro, bone}: arrays of text pieces, so a long recording never becomes one huge string
  function tables(file) {
    const out = {};
    for (const r of read(file)) {
      const p = decode(r.char, r.bytes);
      if (p && p.samples.length && (p.kind !== 'bone' || p.rate_hz)) (out[p.kind] ||= [HEAD[p.kind]]).push(rows(p, r.rxMs));
    }
    return out;
  }

  // What a program on this computer receives: one JSON object per packet.
  function message(p, rxMs) {
    const m = { kind: p.kind, rx_ms: rxMs, pod_ms: p.uptime_ms, rate_hz: p.rate_hz, sequence: p.sequence };
    if (p.kind === 'light') for (const s of p.samples) ((m.counts ||= {})[SLOTS[s.slot]] ||= []).push(s.value);
    else if (p.kind === 'motion') m.mg = p.samples;
    else if (p.kind === 'gyro') m.dps = p.samples.map((s) => s.map((v) => +(v * DPS_PER_COUNT).toFixed(3)));
    else { m.index = p.index; m.gap = p.gap; m.mg = p.samples.map((s) => +(s * MG_PER_COUNT).toFixed(3)); }
    return m;
  }

  return { uuid, LIGHT, MOTION, BONE, GYRO, SLOTS, MG_PER_COUNT, DPS_PER_COUNT, MAGIC, decode, Missed, record, read, tables, message };
});
