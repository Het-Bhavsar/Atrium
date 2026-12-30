// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

/// The pod's vibration stream (docs/ble_gatt.md section 4.4) and the sound file it becomes. Pure Dart.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:atrium/features/research/domain/raw_packets.dart';

/// One Vibration Data notification (0x0207): u16 sequence, u16 rate (Hz), u32 uptime ms and u32 index of the first
/// sample, u8 mode, u8 flags (bit 0: the pod's buffer overflowed just before), then i16 samples of 0.061 mg.
class VibrationPacket {
  const VibrationPacket({
    required this.sequence,
    required this.rateHz,
    required this.uptimeMs,
    required this.index,
    required this.mode,
    required this.gap,
    required this.samples,
  });
  final int sequence;
  final int rateHz;
  final int uptimeMs;
  final int index;
  final int mode;
  final bool gap;
  final List<int> samples;

  static const int headerSize = 14;
  static const double mgPerCount = 0.061;

  static VibrationPacket? parse(Uint8List v) {
    if (v.length < headerSize) return null;
    final b = ByteData.sublistView(v);
    return VibrationPacket(
      sequence: b.getUint16(0, Endian.little),
      rateHz: b.getUint16(2, Endian.little),
      uptimeMs: b.getUint32(4, Endian.little),
      index: b.getUint32(8, Endian.little),
      mode: v[12],
      gap: v[13] & 1 != 0,
      samples: [for (var o = headerSize; o + 2 <= v.length; o += 2) b.getInt16(o, Endian.little)],
    );
  }
}

/// The session's vibration samples, one row each.
String vibrationCsv(Uint8List file) {
  final out = StringBuffer()..writeln('phone_rx_ms,pod_uptime_ms,sample_index,gap_before,skin_normal_mg');
  for (final r in RawFile.read(file)) {
    if (r.char != RawChar.vibrationData) continue;
    final p = VibrationPacket.parse(r.value);
    if (p == null || p.rateHz == 0) continue;
    for (final (i, s) in p.samples.indexed) {
      out.writeln(
        '${r.rxMs},${(p.uptimeMs + i * 1000 / p.rateHz).toStringAsFixed(2)},${p.index + i},${i == 0 && p.gap ? 1 : 0},'
        '${(s * VibrationPacket.mgPerCount).toStringAsFixed(2)}',
      );
    }
  }
  return out.toString();
}

/// What was on screen and when, by the phone's clock (the same one as `phone_rx_ms`).
String cuesCsv(Uint8List file) {
  final out = StringBuffer()..writeln('phone_ms,cue');
  for (final r in RawFile.read(file)) {
    if (r.char != RawChar.label) continue;
    final j = labelOf(r.value);
    if (j['cue'] case final String cue) out.writeln('${r.rxMs},"${cue.replaceAll('"', '""')}"');
  }
  return out.toString();
}

/// A label record's JSON; empty when it can't be read.
Map<String, Object?> labelOf(Uint8List v) {
  try {
    return (jsonDecode(utf8.decode(v)) as Map).cast<String, Object?>();
  } on Object {
    return const {};
  }
}

const int wavRate = 16000;

/// The vibration as a 16 kHz mono WAV: samples lost on the way are silence, gravity and slow movement are filtered out
/// (100 Hz high-pass), and the loudest moment is brought to 70 %. For listening and speech recognition; the CSV has
/// the samples untouched. Null without vibration samples.
Uint8List? vibrationWav(Uint8List file) {
  final x = <double>[];
  var rate = 0;
  int? first;
  double? hold;
  for (final r in RawFile.read(file)) {
    if (r.char != RawChar.vibrationData) continue;
    final p = VibrationPacket.parse(r.value);
    if (p == null || p.rateHz == 0 || p.samples.isEmpty) continue;
    rate = p.rateHz;
    first ??= p.index;
    final missing = p.index - first - x.length;
    // A hole keeps the last value, so the filter sees no step. Ten seconds is not a hole but another run.
    if (missing > 0 && missing < rate * 10) x.addAll(List.filled(missing, hold ?? 0));
    x.addAll([for (final s in p.samples) s.toDouble()]);
    hold = x.last;
  }
  if (rate == 0) return null;

  // Two one-pole high-passes at 100 Hz, started at the first sample so gravity makes no thump.
  final k = math.exp(-2 * math.pi * 100 / rate);
  for (var pass = 0; pass < 2; pass++) {
    var last = x.first;
    var y = 0.0;
    for (var i = 0; i < x.length; i++) {
      y = k * (y + x[i] - last);
      last = x[i];
      x[i] = y;
    }
  }
  final peak = x.fold(0.0, (a, v) => math.max(a, v.abs()));
  final gain = peak == 0 ? 0.0 : 0.7 * 32767 / peak;

  // Windowed-sinc interpolation to 16 kHz; the source rate is always lower, so nothing can alias.
  const half = 12;
  final n = x.length * wavRate ~/ rate;
  final out = ByteData(44 + n * 2);
  void text(int at, String s) => out.buffer.asUint8List().setRange(at, at + 4, ascii.encode(s));
  text(0, 'RIFF');
  out.setUint32(4, 36 + n * 2, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  out
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, wavRate, Endian.little)
    ..setUint32(28, wavRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  out.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    final at = i * rate / wavRate;
    final c = at.floor();
    var v = 0.0;
    for (var j = c - half + 1; j <= c + half; j++) {
      if (j < 0 || j >= x.length) continue;
      final d = at - j;
      final sinc = d == 0 ? 1.0 : math.sin(math.pi * d) / (math.pi * d);
      v += x[j] * sinc * (0.5 + 0.5 * math.cos(math.pi * d / half));
    }
    out.setInt16(44 + i * 2, (v * gain).round().clamp(-32768, 32767), Endian.little);
  }
  return out.buffer.asUint8List();
}
