// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:io';

import 'package:atrium/core/app_state.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/data/reminder_scheduler.dart';
import 'package:atrium/features/day/domain/command.dart';
import 'package:atrium/features/day/domain/entry.dart';
import 'package:atrium/features/settings/data/data_export.dart';
import 'package:atrium/features/workout/data/workout_provider.dart';
import 'package:atrium/features/workout/domain/workout_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';

class FakeScheduler implements ReminderScheduler {
  List<Due> dues = const [];
  bool allowed = true;
  @override
  Future<bool> allow() async => allowed;
  @override
  Future<void> replaceAll(List<Due> d) async => dues = d;
  @override
  Future<void> showNow({required String title, required String body, required String payload}) async {}
  @override
  Stream<String> get opened => const Stream.empty();
}

void main() {
  late Directory dir;
  late Box<Object?> box;
  late FakeScheduler phone;
  var now = DateTime(2026, 12, 29, 14, 20);

  setUp(() async {
    now = DateTime(2026, 12, 29, 14, 20);
    dir = await Directory.systemTemp.createTemp('day');
    Hive.init(dir.path);
    box = await Hive.openBox<Object?>('day');
    await box.put('goal', 3); // not empty: no demo items
    phone = FakeScheduler();
  });
  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  ProviderContainer open() {
    final c = ProviderContainer(
      overrides: [
        dayBoxProvider.overrideWithValue(box),
        reminderSchedulerProvider.overrideWithValue(phone),
        clockProvider.overrideWithValue(() => now),
        pulseSourceProvider.overrideWithValue((s, ended) => ended != null && s > ended ? 140 - (s - ended) ~/ 2 : 140),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));
  List<Due> mine() => [
    for (final d in phone.dues)
      if (!d.id.startsWith('app.')) d,
  ];

  test('what is logged is there after a restart, in time order', () async {
    final a = open();
    final day = a.read(dayLogProvider.notifier);
    for (final said in ['had a headache', 'ate lunch at 1', 'took melatonin yesterday at 10 pm']) {
      day.log(parseCommand(said, now)! as LogCommand);
    }
    day.setGoal(4);
    await settle();
    final b = open().read(dayLogProvider);
    expect([for (final e in b.entries) e.kind], [EntryKind.medicine, EntryKind.meal, EntryKind.symptom]);
    expect(b.weekGoal, 4);
  });

  test('an item that cannot be read is left out, the rest stays', () async {
    await box.put('e:bad', 'x');
    await box.put('w:bad', {'start': 'x'});
    await box.put('e:ok', Entry(id: 'ok', at: now, kind: EntryKind.note, text: 'Hi').toJson());
    expect(open().read(dayLogProvider).entries.single.text, 'Hi');
  });

  test('a reminder reaches the phone, moves with the usual dinner, and leaves with delete', () async {
    final c = open();
    final day = c.read(dayLogProvider.notifier);
    final (:reminder, :allowed) = await day.remind(parseCommand('remind me to take iron with dinner', now)! as RemindCommand);
    expect(allowed, isTrue);
    expect((mine().single.title, mine().single.at, mine().single.daily), ('Take iron', DateTime(2026, 12, 29, 20), true));
    for (final d in [1, 2, 3]) {
      day.log(LogCommand(EntryKind.meal, 'Dinner', DateTime(2026, 12, 29 - d, 21, 15)));
    }
    await settle();
    expect(mine().single.at, DateTime(2026, 12, 29, 21, 15));
    day.removeReminder(reminder.id);
    await settle();
    expect(mine(), isEmpty);
  });

  test('saved but not allowed says so', () async {
    phone.allowed = false;
    final r = await open().read(dayLogProvider.notifier).remind(parseCommand('remind me to call at 7', now)! as RemindCommand);
    expect(r.allowed, isFalse);
  });

  test('the Settings switches schedule and unschedule their own reminders', () async {
    final c = open()..listen(dayLogProvider, (_, _) {});
    await settle();
    expect([for (final d in phone.dues) d.id], containsAll(['app.morning', 'app.bedtime']));
    c.read(appStateProvider.notifier).toggle('bedtime');
    await settle();
    expect([for (final d in phone.dues) d.id], ['app.morning']);
  });

  test('a one-off reminder is dropped a day after it was due', () async {
    final day = open().read(dayLogProvider.notifier);
    await day.remind(RemindCommand('Call', at: DateTime(2026, 12, 29, 19)));
    now = DateTime(2026, 12, 30, 12);
    expect(open().read(dayLogProvider).reminders, hasLength(1));
    now = DateTime(2026, 12, 31, 12);
    expect(open().read(dayLogProvider).reminders, isEmpty);
    await settle();
    expect(box.keys.where((k) => '$k'.startsWith('r:')), isEmpty);
  });

  test('clear empties the box and the phone', () async {
    final day = open().read(dayLogProvider.notifier)..log(LogCommand(EntryKind.note, 'x', now));
    await day.remind(RemindCommand('Call', at: DateTime(2026, 12, 29, 19)));
    await day.clear();
    expect(box.isEmpty, isTrue);
    expect(mine(), isEmpty);
  });

  test('a workout: started, ended, kept at once, recovery added a minute later', () async {
    final c = open()..listen(workoutProvider, (_, _) {});
    final w = c.read(workoutProvider.notifier)..start('Run');
    Future<void> second(int s) async {
      now = DateTime(2026, 12, 29, 14, 20, s);
      await Future<void>.delayed(const Duration(milliseconds: 1010));
    }

    await second(1);
    await second(2);
    expect(c.read(workoutProvider)!.bpm, 140);
    now = DateTime(2026, 12, 29, 14, 30);
    w.end();
    final saved = c.read(dayLogProvider).workouts.single;
    expect((saved.sport, saved.seconds, saved.recoveryBpm), ('Run', 600, null));
    for (final s in [595, 600, 655, 660, 665]) {
      now = DateTime(2026, 12, 29, 14, 20).add(Duration(seconds: s));
      if (s >= 600) await Future<void>.delayed(const Duration(milliseconds: 1010));
    }
    await settle();
    expect(c.read(dayLogProvider).workouts, hasLength(1), reason: 'updated, not added again');
    expect(c.read(workoutProvider)!.recoveryLeft, 0);
  });

  test('export: quoted, and a note cannot become a spreadsheet formula', () {
    final csv = entriesCsv([
      Entry(id: '1', at: now, kind: EntryKind.note, text: 'Said "hi", then left'),
      Entry(id: '2', at: now, kind: EntryKind.note, text: '=HYPERLINK("x")'),
    ]).split('\n');
    expect(csv[1], '2026-12-29T14:20:00,note,"Said ""hi"", then left"');
    expect(csv[2], '2026-12-29T14:20:00,note,"\'=HYPERLINK(""x"")"');
    final ws = workoutsCsv([
      WorkoutSession(id: 'w', sport: 'Run', start: now, seconds: 60, beats: const [(0, 100)], recoveryBpm: 20),
    ]).split('\n');
    expect(ws[1], '2026-12-29T14:20:00,Run,60,100,100,20,');
  });
}
