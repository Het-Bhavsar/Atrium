// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/features/day/domain/entry.dart';
import 'package:atrium/features/day/domain/reminder.dart';
import 'package:atrium/features/day/domain/timeline.dart';
import 'package:atrium/features/insights/data/sample_data.dart';
import 'package:atrium/features/workout/domain/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 29, 14, 20);
Entry e(String id, int day, int h, EntryKind k, String text) => Entry(id: id, at: DateTime(2026, 12, day, h), kind: k, text: text);

void main() {
  final entries = [e('a', 29, 13, EntryKind.meal, 'Ate lunch'), e('b', 29, 9, EntryKind.symptom, 'Headache'), e('c', 28, 20, EntryKind.meal, 'Dinner')];

  test('one day, in order, with the reminders still to come', () {
    final items = buildDay(
      now,
      now: now,
      entries: entries,
      workouts: [
        WorkoutSession(id: 'w', sport: 'Run', start: DateTime(2026, 12, 29, 7), seconds: 1500, beats: const [(0, 140)]),
      ],
      reminders: [
        const Reminder(id: 'r1', text: 'Take iron', meal: MealSlot.dinner),
        const Reminder(id: 'r2', text: 'Stretch', dailyMinute: 8 * 60),
        Reminder(id: 'r3', text: 'Call', at: DateTime(2026, 12, 30, 9)),
      ],
    );
    expect([for (final i in items) i.title], ['Run', 'Headache', 'Ate lunch', 'Take iron']);
    expect(items.last.at, DateTime(2026, 12, 29, 20));
    expect(items.first.detail, '25 min \u00b7 average 140 bpm');
  });

  test('tomorrow shows every reminder due that day, yesterday none', () {
    final rs = [const Reminder(id: 'r2', text: 'Stretch', dailyMinute: 0), Reminder(id: 'r3', text: 'Call', at: DateTime(2026, 12, 30, 9))];
    List<String> on(int d) => [for (final i in buildDay(DateTime(2026, 12, d), now: now, entries: entries, workouts: const [], reminders: rs)) i.title];
    expect(on(30), ['Stretch', 'Call']);
    expect(on(28), ['Dinner']);
  });

  test('sleep and the walks the pod found join their own day only; a started workout replaces an overlapping one', () {
    final d = SampleData.instance;
    List<DayItem> of(List<WorkoutSession> ws) =>
        buildDay(d.today, now: d.today.add(const Duration(hours: 23)), entries: const [], workouts: ws, reminders: const [], metrics: d);
    final plain = of(const []);
    expect(plain.where((i) => i.kind == DayItemKind.woke), hasLength(1));
    expect(buildDay(d.today.subtract(const Duration(days: 1)), now: d.today, entries: const [], workouts: const [], reminders: const [], metrics: d), isEmpty);
    final moved = plain.where((i) => i.kind == DayItemKind.movement).toList();
    if (moved.isNotEmpty) {
      final over = of([WorkoutSession(id: 'w', sport: 'Run', start: moved.first.at, seconds: 600, beats: const [])]);
      expect(over.where((i) => i.kind == DayItemKind.movement), hasLength(moved.length - 1));
    }
  });

  test('search needs every word, newest first, and finds by kind', () {
    expect([for (final x in searchEntries(entries, 'meal')) x.id], ['a', 'c']);
    expect([for (final x in searchEntries(entries, 'HEAD')) x.id], ['b']);
    expect(searchEntries(entries, 'ate dinner'), isEmpty);
    expect(searchEntries(entries, ' '), isEmpty);
  });

  test('eating window', () {
    expect(eatingWindow(entries.where((x) => sameDay(x.at, now))), isNull);
    expect(
      eatingWindow([e('1', 29, 8, EntryKind.meal, ''), e('2', 29, 20, EntryKind.meal, ''), e('3', 29, 22, EntryKind.drink, '')]),
      const Duration(hours: 12),
    );
  });

  test('entries and reminders are stored and read back; bad values give null', () {
    for (final x in entries) {
      expect(Entry.fromJson(x.id, x.toJson())!.toJson(), x.toJson());
    }
    for (final r in [
      const Reminder(id: '1', text: 'a', dailyMinute: 5),
      const Reminder(id: '2', text: 'b', meal: MealSlot.lunch),
      Reminder(id: '3', text: 'c', at: now),
    ]) {
      expect(Reminder.fromJson(r.id, r.toJson())!.toJson(), r.toJson());
    }
    for (final j in [
      null,
      'x',
      <String, Object?>{},
      {'text': 'a'},
      {'text': 'a', 'daily': 5000},
      {'at': 1},
    ]) {
      expect(Reminder.fromJson('x', j), isNull);
      expect(Entry.fromJson('x', j is Map && j.containsKey('at') ? {'at': 'x', 'text': 'y'} : j), isNull);
    }
  });
}
