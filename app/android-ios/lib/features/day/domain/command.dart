// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

/// Turns one plain sentence into something Atrium can do (#28): log an entry, set a reminder, start a workout, or fill in
/// a message, a web search or a question for another app on the phone (#36).
/// Typed or dictated on the phone today; a voice pickup on a later pod would feed the same function. Rules, not a
/// model: it runs offline, and anything it doesn't recognise is kept word for word as a note. English. Pure Dart.
library;

import 'package:atrium/features/day/domain/entry.dart';

sealed class Command {
  const Command();
}

class LogCommand extends Command {
  const LogCommand(this.kind, this.text, this.at);
  final EntryKind kind;
  final String text;
  final DateTime at;
}

/// Exactly one of [at], [dailyMinute] and [meal] is set.
class RemindCommand extends Command {
  const RemindCommand(this.text, {this.at, this.dailyMinute, this.meal});
  final String text;
  final DateTime? at;
  final int? dailyMinute;
  final MealSlot? meal;
}

/// A reminder without a time: the screen asks for one.
class RemindWhenCommand extends Command {
  const RemindWhenCommand(this.text);
  final String text;
}

class WorkoutCommand extends Command {
  const WorkoutCommand(this.sport);
  final String sport;
}

/// Something another app on the phone does with [text]; Atrium only fills it in.
sealed class HandOffCommand extends Command {
  const HandOffCommand(this.text);
  final String text;
}

/// To a name or a number, in Messages, or with [otherApp] in the chat app picked on the share sheet.
class MessageCommand extends HandOffCommand {
  const MessageCommand(this.to, super.text, {this.otherApp = false});
  final String to;
  final bool otherApp;
}

class SearchCommand extends HandOffCommand {
  const SearchCommand(super.text);
}

/// A question for an AI app on this phone.
class AskCommand extends HandOffCommand {
  const AskCommand(super.text);
}

const Map<String, String> _sports = {
  'run': 'Run',
  'running': 'Run',
  'jog': 'Run',
  'walk': 'Walk',
  'walking': 'Walk',
  'ride': 'Ride',
  'cycling': 'Ride',
  'cycle': 'Ride',
  'yoga': 'Yoga',
  'strength': 'Strength',
  'gym': 'Strength',
  'weights': 'Strength',
  'row': 'Row',
  'rowing': 'Row',
  'hike': 'Hike',
  'workout': 'Workout',
  'training': 'Workout',
};

RegExp _r(String s) => RegExp(s, caseSensitive: false);

final _medicine = _r(
  r'\b(pills?|tablets?|capsules?|vitamins?|supplements?|melatonin|ibuprofen|paracetamol|acetaminophen|aspirin|antibiotics?|magnesium|creatine|zinc|omega|probiotics?|insulin|medicines?|medications?|meds?|\d+\s?(mg|mcg|iu))\b|\btook (my |an? |some )?iron\b',
);
final _drink = _r(r'\b(coffee|espresso|tea|chai|wine|beers?|whisky|vodka|cocktails?|alcohol|water|juice|soda)\b');
final _symptom = _r(
  r'\b(headaches?|migraines?|nausea|nauseous|dizzy|dizziness|cramps?|pains?|aches?|aching|sore|fever|cough|sneezing|bloated|heartburn|tired|exhausted|fatigue|anxious|anxiety|stressed|insomnia|itchy|rash|unwell|sick)\b|\b(a|have) cold\b',
);
final _meal = _r(r'\b(ate|eaten|eating|breakfast|brunch|lunch|dinner|supper|snack|snacked|meal)\b');

final _remind = _r(r'^\s*(please\s+)?(set\s+(up\s+)?(a\s+)?reminder|remind\s+me|reminder)\b[\s,:]*');
final _workout = _r(r'^\s*(please\s+)?(start|begin)\s+(an?\s+|my\s+)?(.*)$');
final _lead = _r(r'^\s*(please\s+)?(log|note down|note|write down|remember)(\s+that)?\b[\s,:]*');

// "text mum that ...", "send a message to mum saying ...", "text my wife running late": the name is what stands before
// "that", "saying", a comma or a colon, else one word (two after "my").
final _message = _r(
  r'^(?:please\s+)?(?:send\s+(?:an?\s+)?(text|message|sms|whatsapp)(?:\s+message)?\s+to|(text|message|sms|whatsapp))\s+'
  r'(?:(\+?[\d][\d\s().-]{2,}\d|[^,:]{1,40}?)(?:\s*[,:]\s*|\s+(?:that|saying|to say)\s+)|(my\s+\S+|\S+)\s+)(\S.*)$',
);
// "message from the bank", "text messages are slow": about a message, not one to send.
final _notAName = _r(r'^(from|about|the|a|an|messages?|is|was|says?|said|came|in|on|at|for|size|me|to)\b');
final _search = _r(r'^(?:please\s+)?(?:search(?:\s+(?:the\s+)?(?:web|internet|online))?(?:\s+for)?|google|look\s+up)\s+(\S.*)$');
final _ask = _r(r'^(?:please\s+)?ask\s+(?:the\s+|an?\s+|my\s+)?(?:ai|assistant)\b[\s,:]*(?:to\s+|about\s+)?(\S.*)$');
final _question = _r(
  r"^(?:(?:what|who|where|when|why|how|which)(?:'s|\s+(?:is|are|was|were|does|do|did|can|could|should|would|much|many|long|often|far|to))\b.*|.*\?)$",
);

/// Reads [input] as said at [now]. Empty input gives null.
Command? parseCommand(String input, DateTime now) {
  final said = input.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (said.isEmpty) return null;

  final w = _workout.firstMatch(said);
  if (w != null) {
    for (final word in w[4]!.toLowerCase().split(RegExp('[^a-z]+'))) {
      final sport = _sports[word];
      // "start a workout run": the sport wins over the general word.
      if (sport != null && (sport != 'Workout' || !_sports.keys.any((k) => k != 'workout' && k != 'training' && _r('\\b$k\\b').hasMatch(w[4]!)))) {
        return WorkoutCommand(sport);
      }
    }
  }

  final m = _message.firstMatch(said);
  if (m != null) {
    final to = (m[3] ?? m[4])!.trim();
    if (!_notAName.hasMatch(to)) {
      return MessageCommand(
        to[0].toUpperCase() + to.substring(1),
        m[5]![0].toUpperCase() + m[5]!.substring(1),
        otherApp: (m[1] ?? m[2])!.toLowerCase() == 'whatsapp',
      );
    }
  }
  final find = _search.firstMatch(said);
  if (find != null) return SearchCommand(find[1]!);
  final ask = _ask.firstMatch(said);
  if (ask != null) return AskCommand(ask[1]!);

  final rem = _remind.firstMatch(said);
  if (rem != null) return _reminder(said.substring(rem.end), now);

  if (_question.hasMatch(said)) return AskCommand(said);

  final body = said.replaceFirst(_lead, '');
  final kind = _medicine.hasMatch(body)
      ? EntryKind.medicine
      : _symptom.hasMatch(body)
      ? EntryKind.symptom
      : _meal.hasMatch(body)
      ? EntryKind.meal
      : _drink.hasMatch(body)
      ? EntryKind.drink
      : EntryKind.note;
  final t = _findTime(body, now, future: false);
  final text = _tidy(t == null ? body : body.replaceRange(t.start, t.end, ' '));
  return LogCommand(kind, text.isEmpty ? _tidy(said) : text, t?.at ?? now);
}

Command _reminder(String rest, DateTime now) {
  var s = rest;
  final meal = _r(r'\b(?:every day\s+)?(?:with|at|after|before)\s+(?:my\s+|the\s+)?(breakfast|lunch|dinner)\b').firstMatch(s);
  final daily = _r(r'\b(every ?day|daily|each day|every (morning|evening|night))\b').firstMatch(s);
  if (meal != null) {
    s = s.replaceRange(meal.start, meal.end, ' ').replaceAll(_r(r'\b(every ?day|daily|each day)\b'), ' ');
    return RemindCommand(_task(s), meal: MealSlot.values.byName(meal[1]!.toLowerCase()));
  }
  if (daily != null) {
    s = s.replaceRange(daily.start, daily.end, ' ');
    final t = _findTime(s, now, future: true, daily: daily[2]?.toLowerCase());
    final minute = t != null
        ? minuteOf(t.at)
        : switch (daily[2]?.toLowerCase()) {
            'evening' => 19 * 60,
            'night' => 21 * 60,
            _ => 9 * 60,
          };
    return RemindCommand(_task(t == null ? s : s.replaceRange(t.start, t.end, ' ')), dailyMinute: minute);
  }
  final t = _findTime(s, now, future: true);
  if (t == null) return RemindWhenCommand(_task(s));
  return RemindCommand(_task(s.replaceRange(t.start, t.end, ' ')), at: t.at);
}

String _task(String s) {
  final t = _tidy(s.trim().replaceFirst(_r(r'^(to|that|about|for)\s+'), ''));
  return t.isEmpty ? 'Reminder' : t.replaceFirst(_r(r'\s+to$'), '');
}

/// Single spaces, no stray punctuation at the ends, a capital first letter.
String _tidy(String s) {
  final t = s
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'\s+([,.!?])'), r'$1')
      .replaceAll(RegExp(r'^[\s,.:;]+|[\s,.:;]+$'), '')
      .replaceFirst(_r(r'^to\s+'), '')
      .replaceFirst(_r(r'\s+(since|from|around|about|at|by)$'), '');
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

class _Time {
  const _Time(this.at, this.start, this.end);
  final DateTime at;
  final int start;
  final int end;
}

const _words = {
  'an': 1.0,
  'a': 1.0,
  'one': 1.0,
  'two': 2.0,
  'three': 3.0,
  'four': 4.0,
  'five': 5.0,
  'ten': 10.0,
  'fifteen': 15.0,
  'twenty': 20.0,
  'thirty': 30.0,
  'half an': 0.5,
};
const _amount = r'(\d+(?:\.\d+)?|half an|an|a|one|two|three|four|five|ten|fifteen|twenty|thirty)';
const _unit = r'(minutes?|mins?|hours?|hrs?|days?)';
final _within = _r('\\bin\\s+$_amount\\s+$_unit\\b');
final _ago = _r('\\b$_amount\\s+$_unit\\s+ago\\b');
const _dayWord = '(today|tomorrow|tonight|yesterday|this morning|this afternoon|this evening|last night)';
final _clock = _r('(?:\\b$_dayWord\\s+)?(?:\\b(at|by)\\s+)?\\b(\\d{1,2})(?:[:.](\\d{2}))?\\s*(am|pm|a\\.m\\.|p\\.m\\.)?(?![\\w%])(?:\\s+$_dayWord\\b)?');
final _noon = _r('(?:\\b$_dayWord\\s+)?\\b(?:at\\s+)?(noon|midday|midnight)\\b(?:\\s+$_dayWord\\b)?');
final _dayOnly = _r('\\b$_dayWord\\b');

/// The time said in [s]. With [future] a bare "at 7" is the next 7 o'clock, else the last one.
_Time? _findTime(String s, DateTime now, {required bool future, String? daily}) {
  Duration span(RegExpMatch m) {
    final n = double.tryParse(m[1]!) ?? _words[m[1]!.toLowerCase()]!;
    final u = m[2]!.toLowerCase();
    return Duration(
      minutes:
          (n *
                  (u.startsWith('d')
                      ? 1440
                      : u.startsWith('h')
                      ? 60
                      : 1))
              .round(),
    );
  }

  final m = future ? _within.firstMatch(s) : _ago.firstMatch(s);
  if (m != null) return _Time(future ? now.add(span(m)) : now.subtract(span(m)), m.start, m.end);

  final noon = _noon.firstMatch(s);
  if (noon != null) return _Time(_place(noon[2]!.toLowerCase() == 'midnight' ? 0 : 12, 0, true, noon[1] ?? noon[3], now, future: future), noon.start, noon.end);

  for (final c in _clock.allMatches(s)) {
    final day = c[1] ?? c[6];
    final hour = int.parse(c[3]!);
    final minute = int.parse(c[4] ?? '0');
    final half = c[5]?.toLowerCase().replaceAll('.', '');
    // A bare number is a time only after "at" or with a day; "2 pills" and "3 km" are not.
    if (c[2] == null && c[4] == null && half == null && day == null) continue;
    if (hour > 23 || minute > 59 || (half != null && (hour < 1 || hour > 12))) continue;
    final h = half == null ? hour : hour % 12 + (half == 'pm' ? 12 : 0);
    final fixed = half != null || hour > 12 || hour == 0;
    final part = switch (daily) {
      'morning' => 'this morning',
      'evening' || 'night' => 'tonight',
      _ => day,
    };
    return _Time(_place(h, minute, fixed, part, now, future: future), c.start, c.end);
  }

  final d = _dayOnly.firstMatch(s);
  if (d == null) return null;
  final word = d[1]!.toLowerCase();
  if (word == 'today') return future ? null : _Time(now, d.start, d.end);
  if (word == 'yesterday') return _Time(DateTime(now.year, now.month, now.day - 1, now.hour, now.minute), d.start, d.end);
  final h = switch (word) {
    'tomorrow' => 9,
    'this morning' => 8,
    'this afternoon' => 15,
    'this evening' => 19,
    'last night' => 22,
    _ => 20,
  };
  var at = _place(h, 0, true, word, now, future: future);
  if (!future && at.isAfter(now)) at = now;
  return _Time(at, d.start, d.end);
}

/// [hour] on the day meant. [fixed]: 24-hour or am/pm was said; else both halves of the day are possible.
DateTime _place(int hour, int minute, bool fixed, String? dayWord, DateTime now, {required bool future}) {
  DateTime on(int addDays, int h) => DateTime(now.year, now.month, now.day + addDays, h, minute);
  final word = dayWord?.toLowerCase();
  final pm = hour < 12 ? hour + 12 : hour;
  switch (word) {
    case 'tomorrow':
      // "tomorrow at 8" is the morning; "tomorrow at 3" the afternoon.
      return on(1, fixed || hour >= 7 ? hour : pm);
    case 'tonight' || 'this evening' || 'this afternoon':
      return on(0, fixed ? hour : pm);
    case 'this morning':
      return on(0, hour);
    case 'last night':
      return hour < 5 && fixed ? on(0, hour) : on(-1, fixed ? hour : pm);
    case 'yesterday':
      return on(-1, fixed || hour >= 7 ? hour : pm);
  }
  final hours = fixed ? [hour] : [hour % 12, hour % 12 + 12];
  final all = [
    for (final d in [-1, 0, 1])
      for (final h in hours) on(d, h),
  ]..sort();
  return future ? all.firstWhere((t) => t.isAfter(now)) : all.lastWhere((t) => !t.isAfter(now));
}
