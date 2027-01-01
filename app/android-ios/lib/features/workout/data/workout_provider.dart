// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:math' as math;

import 'package:atrium/core/config.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/insights/data/metrics_provider.dart';
import 'package:atrium/features/insights/domain/metrics.dart';
import 'package:atrium/features/pod/data/pod_session.dart';
import 'package:atrium/features/profile/data/profile_store.dart';
import 'package:atrium/features/workout/domain/workout_session.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Age and weight from the profile, the usual resting pulse from the readings.
final bodyProvider = Provider<Body>((ref) {
  final p = ref.watch(profileProvider);
  final d = ref.watch(metricsProvider);
  final usual = d.usual[Metric.rhr]?.mean ?? 0;
  final rest = usual > 0 ? usual : d.last.rhr;
  final known = rest.isFinite && rest > 0;
  return Body(restingBpm: known ? rest : 60, restKnown: known, age: p.age, weightKg: p.weightKg);
});

/// The pulse right now: the pod's live heart rate, or in the demo one that rises with the workout and falls after it.
final pulseSourceProvider = Provider<int? Function(int second, int? endedAt)>((ref) => kRealData ? (_, _) => ref.read(podSessionProvider).liveBpm : demoPulse);

int demoPulse(int s, int? endedAt) {
  int rising(int t) => (72 + 74 * (1 - math.exp(-t / 45)) + 5 * math.sin(t / 17)).round();
  if (endedAt == null || s <= endedAt) return rising(s);
  final top = rising(endedAt);
  return (72 + (top - 72) * math.exp(-(s - endedAt) / 80)).round();
}

@immutable
class WorkoutRun {
  const WorkoutRun({required this.id, required this.sport, required this.start, this.second = 0, this.beats = const [], this.bpm, this.endedAt});
  final String id;
  final String sport;
  final DateTime start;

  /// Seconds since the start, by the clock: right after the phone slept, too.
  final int second;
  final List<Beat> beats;

  /// Null when the pod gives no pulse.
  final int? bpm;

  /// Second the person pressed End; the pulse is followed a minute more.
  final int? endedAt;

  bool get ended => endedAt != null;
  int get seconds => endedAt ?? second;
  int get recoveryLeft => ended ? math.max(0, endedAt! + recoverySeconds - second) : recoverySeconds;
}

final workoutProvider = NotifierProvider<WorkoutNotifier, WorkoutRun?>(WorkoutNotifier.new);

class WorkoutNotifier extends Notifier<WorkoutRun?> {
  Timer? _tick;

  @override
  WorkoutRun? build() {
    ref.onDispose(() => _tick?.cancel());
    return null;
  }

  DateTime get _now => ref.read(clockProvider)();

  void start(String sport) {
    if (state != null && !state!.ended) return;
    _tick?.cancel();
    _tellPod(running: true);
    state = WorkoutRun(id: ref.read(dayLogProvider.notifier).newId(), sport: sport, start: _now);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _step());
  }

  void _step() {
    final r = state;
    if (r == null) return;
    final s = _now.difference(r.start).inSeconds;
    final bpm = ref.read(pulseSourceProvider)(s, r.endedAt);
    final beats = bpm != null && (r.beats.isEmpty || s > r.beats.last.$1) ? [...r.beats, (s, bpm)] : r.beats;
    state = WorkoutRun(id: r.id, sport: r.sport, start: r.start, second: s, beats: beats, bpm: bpm, endedAt: r.endedAt);
    // Five seconds past the minute, so the reading around the mark is complete.
    if (r.ended && s >= r.endedAt! + recoverySeconds + 5) {
      _tick?.cancel();
      _save(state!);
      _tellPod(running: false);
    }
  }

  void _tellPod({required bool running}) {
    if (kRealData) unawaited(ref.read(podSessionProvider.notifier).workout(running: running));
  }

  /// Ends the workout and keeps it at once; the recovery number is added a minute later if the screen is still open.
  void end() {
    final r = state;
    if (r == null || r.ended) return;
    final s = _now.difference(r.start).inSeconds;
    state = WorkoutRun(id: r.id, sport: r.sport, start: r.start, second: s, beats: r.beats, bpm: r.bpm, endedAt: s);
    _save(state!);
  }

  /// Closes the summary, or throws a started workout away.
  void close() {
    _tick?.cancel();
    _tellPod(running: false);
    state = null;
  }

  void _save(WorkoutRun r) => ref
      .read(dayLogProvider.notifier)
      .putWorkout(
        WorkoutSession(
          id: r.id,
          sport: r.sport,
          start: r.start,
          seconds: r.seconds,
          beats: r.beats,
          recoveryBpm: recoveryFromBeats(r.beats, r.seconds),
          kcal: energyKcal(r.beats, r.seconds, ref.read(bodyProvider)),
        ),
      );
}

/// This week against the goal: started workouts and the runs the pod found today.
final weekGoalProvider = Provider<WeekGoal>((ref) {
  final log = ref.watch(dayLogProvider);
  final d = ref.watch(metricsProvider);
  final now = ref.read(clockProvider)();
  final t = kRealData ? d.today : now;
  return WeekGoal.of(
    [
      for (final w in log.workouts) w.start,
      for (final w in d.workouts)
        if (w.minutes >= 20) DateTime(t.year, t.month, t.day, 0, w.startMinute),
    ],
    goal: log.weekGoal,
    now: now,
  );
});
