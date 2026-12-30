// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';

import 'package:atrium/core/app_state.dart';
import 'package:atrium/core/config.dart';
import 'package:atrium/core/storage/local_store.dart';
import 'package:atrium/features/day/data/reminder_scheduler.dart';
import 'package:atrium/features/day/domain/command.dart';
import 'package:atrium/features/day/domain/entry.dart';
import 'package:atrium/features/day/domain/reminder.dart';
import 'package:atrium/features/workout/domain/workout_session.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive_ce.dart';

/// What the person adds to their day, kept in the Hive box `day` (`local_store.dart`): one key per item, `e:` entries,
/// `r:` reminders, `w:` workouts, and `goal`. Nothing here leaves the phone.
@immutable
class DayLog {
  const DayLog({this.entries = const [], this.reminders = const [], this.workouts = const [], this.weekGoal = defaultWeekGoal});
  final List<Entry> entries;
  final List<Reminder> reminders;
  final List<WorkoutSession> workouts;

  /// Workout days a week; 0 = no goal.
  final int weekGoal;

  static const int defaultWeekGoal = 3;

  DayLog copyWith({List<Entry>? entries, List<Reminder>? reminders, List<WorkoutSession>? workouts, int? weekGoal}) => DayLog(
    entries: entries ?? this.entries,
    reminders: reminders ?? this.reminders,
    workouts: workouts ?? this.workouts,
    weekGoal: weekGoal ?? this.weekGoal,
  );
}

/// The box, or null where there is no storage (tests): the log then lives in memory only.
final dayBoxProvider = Provider<Box<Object?>?>((ref) => LocalStore.box(LocalStore.day));

/// The clock, so tests can set it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final dayLogProvider = NotifierProvider<DayLogNotifier, DayLog>(DayLogNotifier.new);

class DayLogNotifier extends Notifier<DayLog> {
  int _serial = 0;

  Box<Object?>? get _box => ref.read(dayBoxProvider);
  DateTime get _now => ref.read(clockProvider)();

  @override
  DayLog build() {
    final box = ref.watch(dayBoxProvider);
    // Turning the app's own reminders on or off, or a pad change, moves what is scheduled.
    ref.listen(appStateProvider.select((s) => (s.toggles['morning'], s.toggles['bedtime'], s.toggles['pad'], s.padChangedAt)), (_, _) => _schedule());
    if (box == null || (!kRealData && box.isEmpty)) return kRealData ? const DayLog() : demoDay(_now);
    final log = read(box);
    // A one-off reminder that is over a day old has done its job.
    final old = [
      for (final r in log.reminders)
        if (r.at?.isBefore(_now.subtract(const Duration(days: 1))) ?? false) r,
    ];
    for (final r in old) {
      unawaited(box.delete('r:${r.id}'));
    }
    Future.microtask(_schedule);
    return log.copyWith(
      reminders: [
        for (final r in log.reminders)
          if (!old.contains(r)) r,
      ],
    );
  }

  /// Everything readable in [box]; an item that can't be read is left out, not fatal.
  static DayLog read(Box<Object?> box) {
    final entries = <Entry>[];
    final reminders = <Reminder>[];
    final workouts = <WorkoutSession>[];
    for (final k in box.keys) {
      if (k is! String || k.length < 3) continue;
      final id = k.substring(2);
      switch (k.substring(0, 2)) {
        case 'e:':
          final e = Entry.fromJson(id, box.get(k));
          if (e != null) entries.add(e);
        case 'r:':
          final r = Reminder.fromJson(id, box.get(k));
          if (r != null) reminders.add(r);
        case 'w:':
          final w = WorkoutSession.fromJson(id, box.get(k));
          if (w != null) workouts.add(w);
      }
    }
    final goal = box.get('goal');
    return DayLog(
      entries: entries..sort((a, b) => a.at.compareTo(b.at)),
      reminders: reminders,
      workouts: workouts..sort((a, b) => a.start.compareTo(b.start)),
      weekGoal: goal is int && goal >= 0 && goal <= 7 ? goal : DayLog.defaultWeekGoal,
    );
  }

  String newId() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_serial++ % 36).toRadixString(36)}';

  /// The demo's sample items live in memory until the person adds something; then they are stored like the rest.
  void _keep(String key, Object? value) {
    final box = _box;
    if (box == null) return;
    if (!kRealData && box.isEmpty) {
      for (final e in state.entries) {
        unawaited(box.put('e:${e.id}', e.toJson()));
      }
      for (final r in state.reminders) {
        unawaited(box.put('r:${r.id}', r.toJson()));
      }
      for (final w in state.workouts) {
        unawaited(box.put('w:${w.id}', w.toJson()));
      }
    }
    unawaited(value == null ? box.delete(key) : box.put(key, value));
  }

  Entry log(LogCommand c) => putEntry(Entry(id: newId(), at: c.at, kind: c.kind, text: c.text));

  Entry putEntry(Entry e) {
    state = state.copyWith(
      entries: [
        for (final x in state.entries)
          if (x.id != e.id) x,
        e,
      ]..sort((a, b) => a.at.compareTo(b.at)),
    );
    _keep('e:${e.id}', e.toJson());
    // A meal can move the usual time behind a "with dinner" reminder.
    if (e.kind == EntryKind.meal) unawaited(_schedule());
    return e;
  }

  void removeEntry(String id) {
    state = state.copyWith(
      entries: [
        for (final x in state.entries)
          if (x.id != id) x,
      ],
    );
    _keep('e:$id', null);
  }

  /// Adds the reminder and says whether the phone will show it (notifications allowed).
  Future<({Reminder reminder, bool allowed})> remind(RemindCommand c) async {
    final r = Reminder(id: newId(), text: c.text, at: c.at, dailyMinute: c.dailyMinute, meal: c.meal);
    state = state.copyWith(reminders: [...state.reminders, r]);
    _keep('r:${r.id}', r.toJson());
    final allowed = await ref.read(reminderSchedulerProvider)?.allow() ?? false;
    await _schedule();
    return (reminder: r, allowed: allowed);
  }

  void removeReminder(String id) {
    state = state.copyWith(
      reminders: [
        for (final x in state.reminders)
          if (x.id != id) x,
      ],
    );
    _keep('r:$id', null);
    unawaited(_schedule());
  }

  void putWorkout(WorkoutSession w) {
    state = state.copyWith(
      workouts: [
        for (final x in state.workouts)
          if (x.id != w.id) x,
        w,
      ]..sort((a, b) => a.start.compareTo(b.start)),
    );
    _keep('w:${w.id}', w.toJson());
  }

  void removeWorkout(String id) {
    state = state.copyWith(
      workouts: [
        for (final x in state.workouts)
          if (x.id != id) x,
      ],
    );
    _keep('w:$id', null);
  }

  void setGoal(int days) {
    state = state.copyWith(weekGoal: days.clamp(0, 7));
    _keep('goal', state.weekGoal);
  }

  /// "Delete all data" and log out.
  Future<void> clear() async {
    await _box?.clear();
    state = const DayLog();
    await _schedule();
  }

  int mealMinute(MealSlot s) => usualMealMinute(s, state.entries, _now);

  Future<void> _schedule() async {
    final scheduler = ref.read(reminderSchedulerProvider);
    if (scheduler == null) return;
    final app = ref.read(appStateProvider);
    final now = _now;
    await scheduler.replaceAll([
      for (final r in state.reminders)
        if (r.next(now, mealMinute: mealMinute) case final due?) Due(id: r.id, at: due, daily: r.repeats, title: r.text),
      if (app.toggles['morning'] ?? false) Due.daily('app.morning', now, 7, 30, 'Good morning', body: 'Open Atrium to see last night.'),
      if (app.toggles['bedtime'] ?? false) Due.daily('app.bedtime', now, 22, 45, 'Time to wind down'),
      if ((app.toggles['pad'] ?? false) && app.padChangedAt > 0)
        if (DateTime.fromMillisecondsSinceEpoch(app.padChangedAt * 1000).add(const Duration(days: 2)) case final at when at.isAfter(now))
          Due(id: 'app.pad', at: at, daily: false, title: 'Time for a fresh skin pad', body: "It's been 2 days."),
    ]);
  }
}

/// The demo build's day, so the screens show what they are for (`config.dart`).
DayLog demoDay(DateTime now) {
  DateTime at(int h, int m, [int daysAgo = 0]) => DateTime(now.year, now.month, now.day - daysAgo, h, m);
  final entries = [
    Entry(id: 'd1', at: at(8, 10), kind: EntryKind.meal, text: 'Breakfast, oats and a banana'),
    Entry(id: 'd2', at: at(8, 40), kind: EntryKind.drink, text: 'Coffee'),
    Entry(id: 'd3', at: at(11, 25), kind: EntryKind.symptom, text: 'Slight headache'),
    Entry(id: 'd4', at: at(13, 5), kind: EntryKind.meal, text: 'Lunch, dal and rice'),
    Entry(id: 'd5', at: at(21, 30, 1), kind: EntryKind.medicine, text: 'Took magnesium'),
    Entry(id: 'd6', at: at(20, 15, 1), kind: EntryKind.meal, text: 'Dinner at home'),
  ];
  return DayLog(
    entries: [
      for (final e in entries)
        if (!e.at.isAfter(now)) e,
    ]..sort((a, b) => a.at.compareTo(b.at)),
    reminders: const [Reminder(id: 'd7', text: 'Take magnesium', meal: MealSlot.dinner)],
    workouts: [
      WorkoutSession(
        id: 'd8',
        sport: 'Run',
        start: at(7, 5, 2),
        seconds: 1860,
        beats: [for (var s = 0; s <= 1920; s += 10) (s, s <= 1860 ? 118 + (s < 300 ? s ~/ 10 : 30) + (s ~/ 90) % 7 : 152 - (s - 1860) ~/ 2)],
        recoveryBpm: 30,
        kcal: 268,
      ),
    ],
  );
}
