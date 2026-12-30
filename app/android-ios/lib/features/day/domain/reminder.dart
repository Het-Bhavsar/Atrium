// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/features/day/domain/entry.dart';
import 'package:flutter/foundation.dart' show immutable;

/// A reminder (#28): once at a time, every day at a time, or every day with a meal. Pure Dart.
@immutable
class Reminder {
  const Reminder({required this.id, required this.text, this.at, this.dailyMinute, this.meal})
    : assert((at != null ? 1 : 0) + (dailyMinute != null ? 1 : 0) + (meal != null ? 1 : 0) == 1, 'one kind of time');

  final String id;
  final String text;

  /// Once.
  final DateTime? at;

  /// Every day, minutes after local midnight.
  final int? dailyMinute;

  /// Every day at the person's usual time for this meal (`usualMealMinute`).
  final MealSlot? meal;

  bool get repeats => at == null;

  /// The next time it is due after [now]; null when a one-off has passed.
  DateTime? next(DateTime now, {required int Function(MealSlot) mealMinute}) {
    final once = at;
    if (once != null) return once.isAfter(now) ? once : null;
    final m = dailyMinute ?? mealMinute(meal!);
    final today = DateTime(now.year, now.month, now.day, m ~/ 60, m % 60);
    return today.isAfter(now) ? today : DateTime(now.year, now.month, now.day + 1, m ~/ 60, m % 60);
  }

  Map<String, Object?> toJson() => {'text': text, 'at': at?.millisecondsSinceEpoch, 'daily': dailyMinute, 'meal': meal?.name};

  static Reminder? fromJson(String id, Object? j) {
    if (j is! Map || j['text'] is! String) return null;
    final at = j['at'];
    final daily = j['daily'];
    final meal = MealSlot.values.asNameMap()[j['meal']];
    final text = j['text']! as String;
    if (at is int) return Reminder(id: id, text: text, at: DateTime.fromMillisecondsSinceEpoch(at));
    if (daily is int && daily >= 0 && daily < 1440) return Reminder(id: id, text: text, dailyMinute: daily);
    return meal == null ? null : Reminder(id: id, text: text, meal: meal);
  }
}
