// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The settings key for taps on the pod (#32), off by default: watching for them costs the pod's battery.
const String tapsKey = 'taps';

/// One Tap notification (0x0402, docs/ble_gatt.md rev 18): u16 gestures since the pod started, u8 taps (2 or 3), u8 0,
/// u32 time.
@immutable
class PodTap {
  const PodTap({required this.sequence, required this.count, required this.time});
  final int sequence;
  final int count;
  final int time;

  static PodTap? parse(Uint8List v) {
    if (v.length < 8 || (v[2] != 2 && v[2] != 3)) return null;
    final b = ByteData.sublistView(v);
    return PodTap(sequence: b.getUint16(0, Endian.little), count: v[2], time: b.getUint32(4, Endian.little));
  }

  @override
  bool operator ==(Object other) => other is PodTap && other.sequence == sequence && other.count == count && other.time == time;

  @override
  int get hashCode => Object.hash(sequence, count, time);
}

/// The last tap gesture on the pod; the app acts on each new one (`main.dart`).
final podTapProvider = NotifierProvider<PodTaps, PodTap?>(PodTaps.new);

class PodTaps extends Notifier<PodTap?> {
  @override
  PodTap? build() => null;

  void seen(PodTap t) => state = t;
}
