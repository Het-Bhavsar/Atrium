// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:math' as math;

import 'package:atrium/features/insights/domain/scores.dart';
import 'package:atrium/features/workout/domain/fitness.dart';
import 'package:flutter/foundation.dart' show immutable;

/// Who is training: what turns a pulse into zones and oxygen use.
@immutable
class Body {
  const Body({required this.restingBpm, this.age, this.weightKg, this.restKnown = true});
  final double restingBpm;

  /// False while [restingBpm] is a stand-in (no nights yet): zones still work, VO2 max waits.
  final bool restKnown;
  final int? age;
  final int? weightKg;

  double get maxBpm => maxHeartRate(age);
  double? get vo2Max => restKnown ? vo2MaxEstimate(restingBpm: restingBpm, age: age) : null;
}

/// One pulse reading, seconds after the start.
typedef Beat = (int second, int bpm);

/// How long after the end the pulse is still followed, for the recovery number.
const int recoverySeconds = 60;

/// A reading stands for the time to the next one, up to this: longer is a gap in the signal, not training.
const int maxGapSeconds = 10;

/// A workout started and stopped on the phone, from the pod's live pulse (#30).
@immutable
class WorkoutSession {
  const WorkoutSession({required this.id, required this.sport, required this.start, required this.seconds, required this.beats, this.recoveryBpm, this.kcal});

  final String id;
  final String sport;
  final DateTime start;
  final int seconds;
  final List<Beat> beats;

  /// How far the pulse fell in the first minute after the end; null when it wasn't followed that long.
  final int? recoveryBpm;
  final int? kcal;

  DateTime get end => start.add(Duration(seconds: seconds));
  List<Beat> get _during => [
    for (final b in beats)
      if (b.$1 <= seconds) b,
  ];
  int? get averageBpm {
    final d = _during;
    return d.isEmpty ? null : (d.fold(0, (a, b) => a + b.$2) / d.length).round();
  }

  int? get maxBpm {
    final d = _during;
    return d.isEmpty ? null : d.map((b) => b.$2).reduce(math.max);
  }

  Map<String, Object?> toJson() => {
    'sport': sport,
    'start': start.millisecondsSinceEpoch,
    'seconds': seconds,
    'beats': [
      for (final b in beats) ...[b.$1, b.$2],
    ],
    'recovery': recoveryBpm,
    'kcal': kcal,
  };

  static WorkoutSession? fromJson(String id, Object? j) {
    if (j is! Map) return null;
    final start = j['start'];
    final seconds = j['seconds'];
    final sport = j['sport'];
    final beats = j['beats'];
    if (start is! int || seconds is! int || sport is! String || beats is! List || beats.length.isOdd || beats.any((v) => v is! int)) return null;
    final rec = j['recovery'];
    final kcal = j['kcal'];
    return WorkoutSession(
      id: id,
      sport: sport,
      start: DateTime.fromMillisecondsSinceEpoch(start),
      seconds: seconds,
      beats: [for (var i = 0; i < beats.length; i += 2) (beats[i] as int, beats[i + 1] as int)],
      recoveryBpm: rec is int ? rec : null,
      kcal: kcal is int ? kcal : null,
    );
  }
}

/// Seconds in each Effort zone (`scores.dart`), over the workout itself.
List<int> zoneSeconds(List<Beat> beats, int seconds, Body body) {
  final z = List.filled(effortZones.length, 0);
  _each(beats, seconds, (bpm, held) {
    final i = zoneOf(bpm.toDouble(), rest: body.restingBpm, max: body.maxBpm);
    if (i >= 0) z[i] += held;
  });
  return z;
}

/// Energy used, null without a weight or an age, or with no pulse at all.
int? energyKcal(List<Beat> beats, int seconds, Body body) {
  final v = body.vo2Max;
  final kg = body.weightKg;
  if (v == null || kg == null || beats.isEmpty) return null;
  var sum = 0.0;
  _each(beats, seconds, (bpm, held) {
    sum +=
        held /
        60 *
        kcalPerMinute(
          liveVo2(bpm.toDouble(), rest: body.restingBpm, max: body.maxBpm, vo2Max: v),
          weightKg: kg.toDouble(),
        );
  });
  return sum.round();
}

void _each(List<Beat> beats, int seconds, void Function(int bpm, int held) f) {
  for (var i = 0; i < beats.length; i++) {
    final (s, bpm) = beats[i];
    if (s >= seconds) break;
    final next = i + 1 < beats.length ? math.min(beats[i + 1].$1, seconds) : seconds;
    f(bpm, math.min(next - s, maxGapSeconds));
  }
}

/// The fall in pulse over the first minute after [seconds]: the median of the last 10 s of the workout against the
/// median of the 10 s around the one-minute mark. Null when either has no reading.
int? recoveryFromBeats(List<Beat> beats, int seconds) {
  int? median(int from, int to) {
    final xs = [
      for (final b in beats)
        if (b.$1 >= from && b.$1 <= to) b.$2,
    ]..sort();
    return xs.isEmpty ? null : xs[xs.length ~/ 2];
  }

  final end = median(seconds - 10, seconds);
  final later = median(seconds + recoverySeconds - 5, seconds + recoverySeconds + 5);
  return end == null || later == null ? null : end - later;
}

/// This week against the goal, and one sentence when it slips (#31). Weeks start on Monday.
@immutable
class WeekGoal {
  const WeekGoal({required this.done, required this.goal, required this.daysLeft, this.lastWorkout});
  final int done;
  final int goal;

  /// Days left this week, today included.
  final int daysLeft;
  final DateTime? lastWorkout;

  static WeekGoal of(Iterable<DateTime> workouts, {required int goal, required DateTime now}) {
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    // Two sessions on one day are one training day.
    final days = {
      for (final t in workouts)
        if (!t.isBefore(monday) && !t.isAfter(now)) DateTime(t.year, t.month, t.day),
    };
    final past = [
      for (final t in workouts)
        if (!t.isAfter(now)) t,
    ];
    return WeekGoal(done: days.length, goal: goal, daysLeft: 8 - now.weekday, lastWorkout: past.isEmpty ? null : past.reduce((a, b) => a.isAfter(b) ? a : b));
  }

  static const int maxNudgeDays = 10;

  bool get met => done >= goal;

  /// Said only when it helps: the goal is still open and either it needs nearly every day left, or it has been three
  /// days or more since the last workout. Never for someone who hasn't logged a workout yet, or after a long break.
  String? nudge(DateTime now) {
    final last = lastWorkout;
    if (met || goal == 0 || last == null) return null;
    final since = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(last.year, last.month, last.day)).inDays;
    // After a real break, counting the days only nags.
    if (since == 0 || since > maxNudgeDays) return null;
    final need = goal - done;
    if (need >= daysLeft) {
      return need > daysLeft
          ? 'This week\u2019s goal is out of reach now. A short one today still counts.'
          : '$need to go and $daysLeft ${daysLeft == 1 ? 'day' : 'days'} left this week.';
    }
    return since >= 3 ? 'It has been $since days since your last workout.' : null;
  }
}
