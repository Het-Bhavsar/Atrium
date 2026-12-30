// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/features/day/data/hand_off.dart';
import 'package:atrium/features/day/domain/command.dart';
import 'package:atrium/features/day/domain/entry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tuesday 29 December 2026, 14:20.
final now = DateTime(2026, 12, 29, 14, 20);
DateTime at(int h, [int m = 0, int d = 0]) => DateTime(2026, 12, 29 + d, h, m);

void log(String said, EntryKind kind, String text, DateTime when) => test('"$said"', () {
  final c = parseCommand(said, now)! as LogCommand;
  expect((c.kind, c.text, c.at), (kind, text, when));
});

void remind(String said, String text, {DateTime? once, int? daily, MealSlot? meal}) => test('"$said"', () {
  final c = parseCommand(said, now)! as RemindCommand;
  expect((c.text, c.at, c.dailyMinute, c.meal), (text, once, daily, meal));
});

void main() {
  group('log', () {
    log('just had a headache', EntryKind.symptom, 'Just had a headache', now);
    log('headache since 11 am', EntryKind.symptom, 'Headache', at(11));
    log('took 2 vitamin D pills', EntryKind.medicine, 'Took 2 vitamin D pills', now);
    log('took melatonin at 10 last night', EntryKind.medicine, 'Took melatonin', at(22, 0, -1));
    log('trying a new supplement', EntryKind.medicine, 'Trying a new supplement', now);
    log('ate lunch at 1', EntryKind.meal, 'Ate lunch', at(13));
    log('Ate dinner yesterday at 8:30 pm', EntryKind.meal, 'Ate dinner', at(20, 30, -1));
    log('log that I had coffee 20 minutes ago', EntryKind.drink, 'I had coffee', at(14));
    log('coffee half an hour ago', EntryKind.drink, 'Coffee', at(13, 50));
    log('cold coffee', EntryKind.drink, 'Cold coffee', now);
    log('note: call the plumber', EntryKind.note, 'Call the plumber', now);
    log('ran 5 km in the park', EntryKind.note, 'Ran 5 km in the park', now);
    log('the meeting is on floor 12', EntryKind.note, 'The meeting is on floor 12', now);
    log('battery at 80% this week', EntryKind.note, 'Battery at 80% this week', now);
  });

  group('remind', () {
    remind('remind me to call mum at 7', 'Call mum', once: at(19));
    remind('remind me at 1 to stretch', 'Stretch', once: at(1, 0, 1));
    remind('Remind me to stretch in 20 minutes', 'Stretch', once: at(14, 40));
    remind('remind me in an hour to drink water', 'Drink water', once: at(15, 20));
    remind('remind me tomorrow at 8 to book the dentist', 'Book the dentist', once: at(8, 0, 1));
    remind('remind me tomorrow to book the dentist', 'Book the dentist', once: at(9, 0, 1));
    remind('set a reminder to lock the door tonight at 11', 'Lock the door', once: at(23));
    remind('remind me to leave at 18:45', 'Leave', once: at(18, 45));
    remind('remind me to eat at noon', 'Eat', once: at(12, 0, 1));
    remind('remind me to take iron with dinner', 'Take iron', meal: MealSlot.dinner);
    remind('remind me every day at 9 pm to take magnesium', 'Take magnesium', daily: 21 * 60);
    remind('remind me to take vitamin D every morning', 'Take vitamin D', daily: 9 * 60);
    remind('remind me every evening at 8 to stretch', 'Stretch', daily: 20 * 60);

    test('without a time it asks when', () {
      final c = parseCommand('remind me to call the bank', now)!;
      expect(c, isA<RemindWhenCommand>());
      expect((c as RemindWhenCommand).text, 'Call the bank');
    });
  });

  group('workout', () {
    for (final (said, sport) in [
      ('start a run', 'Run'),
      ('Start workout', 'Workout'),
      ('begin my yoga', 'Yoga'),
      ('start a strength workout', 'Strength'),
      ('start workout run', 'Run'),
    ]) {
      test('"$said"', () => expect((parseCommand(said, now)! as WorkoutCommand).sport, sport));
    }
    test('"started a new book" is a note', () => expect(parseCommand('started a new book', now), isA<LogCommand>()));
    test('"start of the new project" is a note', () => expect(parseCommand('start of the new project', now), isA<LogCommand>()));
  });

  test('nothing said gives nothing', () => expect(parseCommand('   ', now), isNull));

  test('a log is never in the future, a reminder never in the past', () {
    for (var h = 0; h < 24; h++) {
      for (var said = 0; said < 24; said++) {
        final t = DateTime(2026, 3, 14, h, 30);
        expect((parseCommand('ate at $said:15', t)! as LogCommand).at.isAfter(t), isFalse);
        expect((parseCommand('remind me to eat at $said:15', t)! as RemindCommand).at!.isAfter(t), isTrue);
      }
    }
  });

  test('odd input never throws and keeps the words', () {
    for (final s in ['at', '7', 'remind me', '99:99', 'in minutes', 'every day', 'Took 500 mg', '🙂 good day', 'remind me with dinner', 'at 25 pm']) {
      expect(parseCommand(s, now), isNotNull, reason: s);
    }
    expect((parseCommand('🙂 good day', now)! as LogCommand).text, '🙂 good day');
  });

  group('usual meal time', () {
    Entry meal(int day, int h, int m) => Entry(id: '$day$h', at: at(h, m, -day), kind: EntryKind.meal, text: 'Dinner');
    test('default until three meals are logged', () => expect(usualMealMinute(MealSlot.dinner, [meal(1, 21, 0), meal(2, 21, 0)], now), 20 * 60));
    test('then the median of the last 14 days', () {
      expect(usualMealMinute(MealSlot.dinner, [meal(1, 21, 0), meal(2, 19, 30), meal(3, 20, 40), meal(40, 17, 0), meal(1, 13, 0)], now), 20 * 60 + 40);
    });
  });

  group('message', () {
    void message(String said, String to, String text, {bool other = false}) => test('"$said"', () {
      final c = parseCommand(said, now)! as MessageCommand;
      expect((c.to, c.text, c.otherApp), (to, text, other));
    });
    message("text mum I'm running late", 'Mum', "I'm running late");
    message('text my wife dinner at 8', 'My wife', 'Dinner at 8');
    message('send a message to Asha Patel saying see you at 5', 'Asha Patel', 'See you at 5');
    message('message Ravi: the parcel came', 'Ravi', 'The parcel came');
    message('Please send a text to mum that I got home', 'Mum', 'I got home');
    message('whatsapp mum call me', 'Mum', 'Call me', other: true);
    message('text +91 98765 43210, on my way', '+91 98765 43210', 'On my way');
  });

  group('search and ask', () {
    void search(String said, String q) => test('"$said"', () => expect((parseCommand(said, now)! as SearchCommand).text, q));
    void ask(String said, String q) => test('"$said"', () => expect((parseCommand(said, now)! as AskCommand).text, q));
    search('search for yoga classes near me', 'yoga classes near me');
    search('search the web for magnesium and sleep', 'magnesium and sleep');
    search('look up the weather in Pune', 'the weather in Pune');
    ask('ask AI to plan a light dinner', 'plan a light dinner');
    ask('how much magnesium is in spinach?', 'how much magnesium is in spinach?');
    ask('what is a normal resting heart rate', 'what is a normal resting heart rate');
    // "ask mum" is a note, not a question for an app.
    log('ask mum about dinner', EntryKind.meal, 'Ask mum about dinner', now);
    log('message from the bank', EntryKind.note, 'Message from the bank', now);
    log('text messages kept me awake', EntryKind.note, 'Text messages kept me awake', now);
    log('how I slept: badly', EntryKind.note, 'How I slept: badly', now);
  });

  group('hand off', () {
    test('a name stays out of the link, a number goes in', () {
      expect('${handOffLink(const MessageCommand('Mum', 'Late & sorry?'))}', 'sms:?&body=Late%20%26%20sorry%3F');
      expect('${handOffLink(const MessageCommand('+91 98765-43210', 'Hi'))}', 'sms:+919876543210?&body=Hi');
    });
    test('search opens the browser, the rest the share sheet', () {
      expect('${handOffLink(const SearchCommand('yoga & sleep'))}', 'https://duckduckgo.com/?q=yoga+%26+sleep');
      expect(handOffLink(const AskCommand('why?')), isNull);
      expect(handOffLink(const MessageCommand('Mum', 'Hi', otherApp: true)), isNull);
    });
  });
}
