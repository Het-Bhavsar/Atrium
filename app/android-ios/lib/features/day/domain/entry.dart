// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

/// What the person tells Atrium about their day (#28): meals, medicines, symptoms, drinks and notes. Pure Dart.
library;

import 'package:flutter/foundation.dart' show immutable;

enum EntryKind { note, meal, medicine, symptom, drink }

extension EntryKindLabel on EntryKind {
  String get label => switch (this) {
    EntryKind.note => 'Note',
    EntryKind.meal => 'Meal',
    EntryKind.medicine => 'Medicine',
    EntryKind.symptom => 'Symptom',
    EntryKind.drink => 'Drink',
  };
}

@immutable
class Entry {
  const Entry({required this.id, required this.at, required this.kind, required this.text});

  final String id;
  final DateTime at;
  final EntryKind kind;
  final String text;

  Entry copyWith({DateTime? at, EntryKind? kind, String? text}) => Entry(id: id, at: at ?? this.at, kind: kind ?? this.kind, text: text ?? this.text);

  Map<String, Object?> toJson() => {'at': at.millisecondsSinceEpoch, 'kind': kind.name, 'text': text};

  /// Null when the stored value can't be read.
  static Entry? fromJson(String id, Object? j) {
    if (j is! Map) return null;
    final at = j['at'];
    final text = j['text'];
    if (at is! int || text is! String) return null;
    return Entry(id: id, at: DateTime.fromMillisecondsSinceEpoch(at), kind: EntryKind.values.asNameMap()[j['kind']] ?? EntryKind.note, text: text);
  }
}

/// Breakfast, lunch and dinner, for "with dinner" reminders and the eating window.
enum MealSlot { breakfast, lunch, dinner }

extension MealSlotTime on MealSlot {
  /// Used until there are logged meals to learn from, minutes after midnight.
  int get defaultMinute => switch (this) {
    MealSlot.breakfast => 8 * 60 + 30,
    MealSlot.lunch => 13 * 60,
    MealSlot.dinner => 20 * 60,
  };

  /// The part of the day a meal of this slot falls in, minutes after midnight.
  (int, int) get window => switch (this) {
    MealSlot.breakfast => (4 * 60, 11 * 60),
    MealSlot.lunch => (11 * 60, 16 * 60),
    MealSlot.dinner => (17 * 60, 24 * 60),
  };
}

int minuteOf(DateTime t) => t.hour * 60 + t.minute;

/// When this person usually has [slot]: the median of the logged meals of the last 14 days in its window (three or
/// more), else the default.
int usualMealMinute(MealSlot slot, Iterable<Entry> entries, DateTime now) {
  final (lo, hi) = slot.window;
  final since = now.subtract(const Duration(days: 14));
  final xs = [
    for (final e in entries)
      if (e.kind == EntryKind.meal && e.at.isAfter(since) && !e.at.isAfter(now) && minuteOf(e.at) >= lo && minuteOf(e.at) < hi) minuteOf(e.at),
  ]..sort();
  if (xs.length < 3) return slot.defaultMinute;
  final n = xs.length;
  return n.isOdd ? xs[n ~/ 2] : (xs[n ~/ 2 - 1] + xs[n ~/ 2]) ~/ 2;
}

/// First to last meal of a day; null with fewer than two.
Duration? eatingWindow(Iterable<Entry> day) {
  final at = [
    for (final e in day)
      if (e.kind == EntryKind.meal) e.at,
  ]..sort();
  return at.length < 2 ? null : at.last.difference(at.first);
}
