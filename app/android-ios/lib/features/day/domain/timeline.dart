// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

/// One line for everything in a day (#29): what the person logged, workouts, sleep, walks and runs the pod found, and
/// reminders still to come. Built from what is on the phone; nothing here is stored twice. Pure Dart.
library;

import 'package:atrium/features/day/domain/entry.dart';
import 'package:atrium/features/day/domain/reminder.dart';
import 'package:atrium/features/insights/domain/metrics_source.dart';
import 'package:atrium/features/workout/domain/workout_session.dart';
import 'package:flutter/foundation.dart' show immutable;

enum DayItemKind { entry, workout, movement, woke, reminder }

@immutable
class DayItem {
  const DayItem({required this.at, required this.kind, required this.title, this.detail, this.entry, this.workout, this.reminder});
  final DateTime at;
  final DayItemKind kind;
  final String title;
  final String? detail;
  final Entry? entry;
  final WorkoutSession? workout;
  final Reminder? reminder;
}

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// The items of [day], earliest first. [metrics] adds sleep and movement, which it holds for its own latest day only
/// ([metricsDay], its `today` unless given: the demo's sample day stands for whatever day it is).
List<DayItem> buildDay(
  DateTime day, {
  required DateTime now,
  required Iterable<Entry> entries,
  required Iterable<WorkoutSession> workouts,
  required Iterable<Reminder> reminders,
  MetricsSource? metrics,
  DateTime? metricsDay,
}) {
  final items = <DayItem>[
    for (final e in entries)
      if (sameDay(e.at, day)) DayItem(at: e.at, kind: DayItemKind.entry, title: e.text, detail: e.kind == EntryKind.note ? null : e.kind.label, entry: e),
    for (final w in workouts)
      if (sameDay(w.start, day))
        DayItem(
          at: w.start,
          kind: DayItemKind.workout,
          title: w.sport,
          detail: ['${(w.seconds / 60).ceil()} min', if (w.averageBpm != null) 'average ${w.averageBpm} bpm'].join(' \u00b7 '),
          workout: w,
        ),
  ];
  final m = metrics;
  if (m != null && !m.isEmpty && sameDay(metricsDay ?? m.today, day)) {
    DateTime at(int minute) => DateTime(day.year, day.month, day.day, 0, minute);
    final slept = '${m.asleep ~/ 60} h ${m.asleep % 60} min asleep';
    if (m.asleep > 0) items.add(DayItem(at: at(m.wakeMinute), kind: DayItemKind.woke, title: 'Woke up', detail: slept));
    for (final w in m.workouts) {
      final start = at(w.startMinute);
      final end = start.add(Duration(minutes: w.minutes));
      // A workout started on the phone already covers this stretch.
      if (workouts.any((s) => s.start.isBefore(end) && s.end.isAfter(start))) continue;
      items.add(
        DayItem(
          at: start,
          kind: DayItemKind.movement,
          title: w.kind,
          detail: ['${w.minutes} min', if (w.avgBpm > 0) 'average ${w.avgBpm} bpm'].join(' \u00b7 '),
        ),
      );
    }
  }
  if (!day.isBefore(DateTime(now.year, now.month, now.day))) {
    int mealMinute(MealSlot s) => usualMealMinute(s, entries, now);
    for (final r in reminders) {
      final due = r.next(sameDay(day, now) ? now : day.subtract(const Duration(microseconds: 1)), mealMinute: mealMinute);
      if (due != null && sameDay(due, day)) items.add(DayItem(at: due, kind: DayItemKind.reminder, title: r.text, detail: reminderWhen(r), reminder: r));
    }
  }
  return items..sort((a, b) => a.at.compareTo(b.at));
}

String reminderWhen(Reminder r) => r.meal != null
    ? 'Every day with ${r.meal!.name}'
    : r.dailyMinute != null
    ? 'Every day'
    : 'Reminder';

/// Entries whose words match every word of [query], newest first: the way back to "when did I last ...".
List<Entry> searchEntries(Iterable<Entry> entries, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const [];
  return [
    for (final e in entries)
      if (words.every((w) => e.text.toLowerCase().contains(w) || e.kind.label.toLowerCase().startsWith(w))) e,
  ]..sort((a, b) => b.at.compareTo(a.at));
}
