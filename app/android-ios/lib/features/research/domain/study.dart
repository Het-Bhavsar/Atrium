// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

/// Labelled clips (#33, #34): someone wearing a pod does one thing on cue while the pod sends its vibration signal, so
/// there is something to teach and test a detector with. Pure Dart.
library;

/// One instruction on screen, and what it is in the file.
class Cue {
  const Cue(this.text, this.seconds, {this.say = false});
  final String text;
  final int seconds;

  /// A sentence to read aloud.
  final bool say;
}

enum StudyKind { talking, chewing, drinking, jaw, snoring, still, walking }

extension StudyKindInfo on StudyKind {
  String get title => switch (this) {
    StudyKind.talking => 'Talking',
    StudyKind.chewing => 'Chewing',
    StudyKind.drinking => 'Drinking',
    StudyKind.jaw => 'Jaw clench',
    StudyKind.snoring => 'Snoring',
    StudyKind.still => 'Sitting still',
    StudyKind.walking => 'Walking',
  };

  String get about => switch (this) {
    StudyKind.talking => 'Read six short sentences aloud in your normal voice.',
    StudyKind.chewing => 'Have something crunchy ready, such as nuts or toast.',
    StudyKind.drinking => 'Have a glass of water ready.',
    StudyKind.jaw => 'Close your teeth firmly, not hard. Stop if it hurts.',
    StudyKind.snoring => 'Lie down and make a snoring sound. Real snoring still has to be recorded in a nap.',
    StudyKind.still => 'Sit and breathe normally. This is what the others are compared with.',
    StudyKind.walking => 'Walk around the room at your normal pace.',
  };

  List<Cue> get cues => switch (this) {
    StudyKind.talking => const [
      Cue('Log that I had lunch at one', 5, say: true),
      Cue('Remind me to stretch in twenty minutes', 5, say: true),
      Cue('Start a run', 4, say: true),
      Cue('I have a slight headache', 5, say: true),
      Cue('Text mum that I am on my way', 5, say: true),
      Cue('I took two vitamin pills', 5, say: true),
    ],
    StudyKind.chewing => const [Cue('Rest', 5), Cue('Chew', 25), Cue('Rest', 5), Cue('Chew', 25)],
    StudyKind.drinking => [
      for (var i = 0; i < 6; i++) ...const [Cue('Rest', 4), Cue('Take a sip and swallow', 5)],
    ],
    StudyKind.jaw => [
      for (var i = 0; i < 8; i++) ...const [Cue('Rest', 3), Cue('Clench', 3)],
    ],
    StudyKind.snoring => const [Cue('Breathe normally', 10), Cue('Snore', 20), Cue('Breathe normally', 10), Cue('Snore', 20)],
    StudyKind.still => const [Cue('Sit still', 30)],
    StudyKind.walking => const [Cue('Stand still', 5), Cue('Walk', 30)],
  };

  int get seconds => cues.fold(0, (a, c) => a + c.seconds);

  /// Everything read aloud, for scoring speech recognition.
  String get script => [
    for (final c in cues)
      if (c.say) c.text,
  ].join(' ');
}

List<String> _wordsOf(String s) => [
  for (final w in s.toLowerCase().split(RegExp(r"[^a-z0-9']+")))
    if (w.isNotEmpty) w,
];

/// The share of [script]'s words that [heard] got right, 0 to 1: one less the word error rate, never below 0.
double wordsRight(String script, String heard) {
  final a = _wordsOf(script);
  final b = _wordsOf(heard);
  if (a.isEmpty) return 0;
  var row = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      final swap = row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
      final skip = (row[j] < next[j - 1] ? row[j] : next[j - 1]) + 1;
      next.add(swap < skip ? swap : skip);
    }
    row = next;
  }
  final right = 1 - row.last / a.length;
  return right < 0 ? 0 : right;
}
