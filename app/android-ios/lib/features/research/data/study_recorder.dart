// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:atrium/core/config.dart';
import 'package:atrium/features/insights/data/metrics_provider.dart';
import 'package:atrium/features/pod/data/pod_api.g.dart';
import 'package:atrium/features/pod/data/pod_link.dart';
import 'package:atrium/features/pod/data/pod_session.dart';
import 'package:atrium/features/research/data/raw_recorder.dart';
import 'package:atrium/features/research/data/raw_store.dart';
import 'package:atrium/features/research/domain/raw_packets.dart';
import 'package:atrium/features/research/domain/study.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The pod's vibration stream, or a made-up one in the demo.
abstract interface class VibrationSource {
  bool get demo;
  Stream<Uint8List> get packets;

  /// False as soon as the pod is out of reach.
  Stream<bool> get connected;
  Future<void> start();

  /// Back to the mode the person chose.
  Future<void> stop();
}

class PodVibration implements VibrationSource {
  PodVibration(this.link, this.session);
  final PodLink link;
  final PodSession session;

  @override
  bool get demo => false;
  @override
  Stream<Uint8List> get packets => link.vibration();
  @override
  Stream<bool> get connected => link.states.map((s) => s == LinkState.connected).distinct();
  @override
  Future<void> start() => link.startVibration();
  @override
  Future<void> stop() async {
    await link.stopVibration();
    await session.restoreMode();
  }
}

/// Noise on gravity with a 140 Hz hum that comes and goes, in the pod's own packets.
class DemoVibration implements VibrationSource {
  final _out = StreamController<Uint8List>.broadcast();
  final _rng = math.Random(5);
  Timer? _timer;
  int _seq = 0;

  @override
  bool get demo => true;
  @override
  Stream<Uint8List> get packets => _out.stream;
  @override
  Stream<bool> get connected => const Stream.empty();
  @override
  Future<void> start() async {
    _seq = 0;
    _timer ??= Timer.periodic(const Duration(milliseconds: 120), (_) {
      for (var i = 0; i < 4; i++) {
        _out.add(demoVibrationPacket(_seq++, _rng));
      }
    });
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
  }
}

@visibleForTesting
Uint8List demoVibrationPacket(int seq, math.Random rng) {
  const n = 115;
  final b = ByteData(14 + n * 2)
    ..setUint16(0, seq & 0xFFFF, Endian.little)
    ..setUint16(2, 3840, Endian.little)
    ..setUint32(4, seq * n * 1000 ~/ 3840, Endian.little)
    ..setUint32(8, seq * n, Endian.little)
    ..setUint8(12, 10);
  for (var i = 0; i < n; i++) {
    final t = (seq * n + i) / 3840;
    final hum = 300 * math.sin(2 * math.pi * 140 * t) * math.max(0, math.sin(2 * math.pi * 0.8 * t));
    b.setInt16(14 + i * 2, (4000 + hum + 60 * (rng.nextDouble() - 0.5)).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}

final vibrationSourceProvider = Provider<VibrationSource?>((ref) {
  if (!kRealData) return DemoVibration();
  final link = ref.watch(podLinkProvider);
  return link == null ? null : PodVibration(link, ref.read(podSessionProvider.notifier));
});

@immutable
class StudyState {
  const StudyState({this.kind, this.cue = 0, this.left = 0, this.saved, this.error});

  /// What is being recorded; null when nothing is.
  final StudyKind? kind;
  final int cue;

  /// Seconds left of the cue on screen.
  final int left;
  final RawSession? saved;
  final String? error;

  bool get running => kind != null;
}

final studyProvider = NotifierProvider<StudyRecorder, StudyState>(StudyRecorder.new);

/// Records one labelled clip: the pod goes to its vibration mode, the cues run by the clock and are written into the
/// same file as the signal, and the pod goes back to its usual mode at the end, whatever ended it.
class StudyRecorder extends Notifier<StudyState> {
  RawSessionWriter? _writer;
  StreamSubscription<Uint8List>? _packets;
  StreamSubscription<bool>? _link;
  Timer? _tick;
  int _silent = 0;

  /// No signal for this long ends the clip.
  static const int silentSeconds = 5;

  @override
  StudyState build() {
    ref.onDispose(() {
      _tick?.cancel();
      unawaited(_packets?.cancel());
      unawaited(_link?.cancel());
      _writer?.close();
    });
    return const StudyState();
  }

  Future<void> start(StudyKind kind, {required int person}) async {
    if (state.running) return;
    final source = ref.read(vibrationSourceProvider);
    if (source == null || (kRealData && !ref.read(podSessionProvider).connected)) {
      state = const StudyState(error: 'Wear your pod near this phone first.');
      return;
    }
    state = StudyState(kind: kind, left: kind.cues.first.seconds);
    try {
      final store = await ref.read(rawStoreProvider.future);
      _writer = store.open(DateTime.now().millisecondsSinceEpoch, demo: source.demo);
      _label({'label': kind.name, 'person': person});
      _silent = 0;
      _packets = source.packets.listen(_onPacket);
      _link = source.connected.listen((up) {
        if (!up) unawaited(_end(error: 'The pod went out of reach. The clip up to then is kept.'));
      });
      await source.start();
      _label({'cue': kind.cues.first.text});
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => _second());
    } on Object {
      await _end(error: "The pod couldn't start. Take it off the Plinth, wear it and try again.");
    }
  }

  void _label(Map<String, Object?> j) => _writer?.add(RawChar.label, utf8.encode(jsonEncode(j)), DateTime.now().millisecondsSinceEpoch);

  void _onPacket(Uint8List p) {
    _silent = 0;
    try {
      _writer?.add(RawChar.vibrationData, p, DateTime.now().millisecondsSinceEpoch);
    } on RawCapReached {
      unawaited(_end(error: 'Recordings reached 500 MB. Export and delete some first.'));
    }
  }

  void _second() {
    final kind = state.kind;
    if (kind == null) return;
    if (++_silent > silentSeconds) {
      unawaited(_end(error: 'The pod sent no signal. Take it off the Plinth, wear it and try again.'));
      return;
    }
    if (state.left > 1) {
      state = StudyState(kind: kind, cue: state.cue, left: state.left - 1);
    } else if (state.cue + 1 < kind.cues.length) {
      final next = kind.cues[state.cue + 1];
      _label({'cue': next.text});
      state = StudyState(kind: kind, cue: state.cue + 1, left: next.seconds);
    } else {
      unawaited(_end());
    }
  }

  Future<void> stop() => _end();

  Future<void> _end({String? error}) async {
    final w = _writer;
    if (!state.running) return;
    _writer = null;
    _tick?.cancel();
    unawaited(_packets?.cancel());
    unawaited(_link?.cancel());
    w?.close();
    final kept = w != null && w.stats.packets > 0 ? w.session : null;
    state = StudyState(saved: kept, error: error);
    try {
      await ref.read(vibrationSourceProvider)?.stop();
    } on Object {
      // Out of reach: the pod left the mode by itself when the link dropped.
    }
    if (ref.mounted) await ref.read(rawRecorderProvider.notifier).storageChanged();
  }
}
