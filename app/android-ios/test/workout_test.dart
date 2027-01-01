// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/features/workout/domain/fitness.dart';
import 'package:atrium/features/workout/domain/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';

const body = Body(restingBpm: 55, age: 34, weightKg: 58);

void main() {
  group('fitness', () {
    test('VO2 max is 15.3 x maximum / resting pulse', () {
      // 208 - 0.7 x 34 = 184.2; 15.3 x 184.2 / 55
      expect(vo2MaxEstimate(restingBpm: 55, age: 34), closeTo(51.24, 0.01));
    });
    test('no age or no plausible resting pulse gives no number', () {
      expect(vo2MaxEstimate(restingBpm: 55, age: null), isNull);
      expect(vo2MaxEstimate(restingBpm: 0, age: 34), isNull);
      expect(vo2MaxEstimate(restingBpm: double.nan, age: 34), isNull);
    });
    test('live VO2 runs from rest to the maximum', () {
      final v = body.vo2Max!;
      double live(double bpm) => liveVo2(bpm, rest: 55, max: body.maxBpm, vo2Max: v);
      expect(live(55), restingVo2);
      expect(live(40), restingVo2, reason: 'below rest is rest');
      expect(live(body.maxBpm), closeTo(v, 1e-9));
      expect(live(220), closeTo(v, 1e-9), reason: 'never above the maximum');
      expect(live((55 + body.maxBpm) / 2), closeTo((restingVo2 + v) / 2, 1e-9));
    });
    test('energy: 40 ml/kg/min at 58 kg is 11.6 kcal a minute', () => expect(kcalPerMinute(40, weightKg: 58), closeTo(11.6, 1e-9)));
  });

  group('session', () {
    final steady = [for (var s = 0; s < 600; s++) (s, 140)];
    test('zones add up to the time with a pulse', () {
      final z = zoneSeconds(steady, 600, body);
      expect(z.reduce((a, b) => a + b), 600);
      expect(z[2], 600, reason: '140 bpm is 66 % of reserve: Brisk');
    });
    test('a gap in the signal is not counted as training', () {
      final z = zoneSeconds([(0, 140), (1, 140), (300, 140)], 301, body);
      expect(z[2], 1 + maxGapSeconds + 1);
    });
    test('energy needs a weight, an age and a pulse', () {
      expect(energyKcal(steady, 600, body), closeTo(102, 3));
      expect(energyKcal(steady, 600, const Body(restingBpm: 55, age: 34)), isNull);
      expect(energyKcal(const [], 600, body), isNull);
    });
    test('recovery is the fall over the first minute', () {
      final beats = [...steady, for (var s = 600; s <= 665; s++) (s, 140 - ((s - 600) * 0.5).round())];
      expect(recoveryFromBeats(beats, 600), 30);
      expect(recoveryFromBeats(steady, 600), isNull, reason: 'stopped following');
    });
    test('average and maximum leave the minute after the end out', () {
      final s = WorkoutSession(id: '1', sport: 'Run', start: DateTime(2026), seconds: 2, beats: const [(0, 100), (1, 120), (2, 140), (30, 60)]);
      expect((s.averageBpm, s.maxBpm), (120, 140));
    });
    test('stored and read back the same', () {
      final s = WorkoutSession(id: '1', sport: 'Run', start: DateTime(2026, 12, 29, 7), seconds: 600, beats: steady, recoveryBpm: 28, kcal: 101);
      final r = WorkoutSession.fromJson('1', s.toJson())!;
      expect(r.toJson(), s.toJson());
      expect(r.beats.length, 600);
    });
    test('unreadable stored values give null, not a crash', () {
      for (final j in [
        null,
        1,
        <String, Object?>{},
        {
          'start': 1,
          'seconds': 1,
          'sport': 'Run',
          'beats': [1],
        },
        {
          'start': 1,
          'seconds': 1,
          'sport': 'Run',
          'beats': ['a', 'b'],
        },
      ]) {
        expect(WorkoutSession.fromJson('x', j), isNull);
      }
    });
  });

  group('week goal', () {
    final wed = DateTime(2026, 12, 30, 18); // a Wednesday
    WeekGoal goal(List<DateTime> w, [DateTime? now]) => WeekGoal.of(w, goal: 3, now: now ?? wed);
    test('two sessions on one day count once; last week does not count', () {
      final g = goal([DateTime(2026, 12, 29, 7), DateTime(2026, 12, 29, 19), DateTime(2026, 12, 27, 9)]);
      expect((g.done, g.daysLeft), (1, 5));
    });
    test('no nudge for a newcomer, on a training day, or once the goal is met', () {
      expect(goal([]).nudge(wed), isNull);
      expect(goal([DateTime(2026, 12, 30, 7)]).nudge(wed), isNull);
      expect(goal([DateTime(2026, 12, 28), DateTime(2026, 12, 29), DateTime(2026, 12, 30, 1)]).nudge(wed), isNull);
    });
    test('after three days without one', () => expect(goal([DateTime(2026, 12, 26)]).nudge(wed), contains('4 days')));
    test('no counting after a long break', () => expect(goal([DateTime(2026, 11, 6)]).nudge(wed), isNull));
    test('when every day left is needed', () {
      final sat = DateTime(2027, 1, 2, 10);
      expect(goal([DateTime(2026, 12, 28)], sat).nudge(sat), '2 to go and 2 days left this week.');
      final sun = DateTime(2027, 1, 3, 10);
      expect(goal([DateTime(2026, 12, 28)], sun).nudge(sun), contains('out of reach'));
    });
  });
}
