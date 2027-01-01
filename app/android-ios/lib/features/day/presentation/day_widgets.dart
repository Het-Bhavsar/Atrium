// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:math' as math;

import 'package:atrium/core/routes/app_router.dart';
import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/core/widgets/graphics.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/data/hand_off.dart';
import 'package:atrium/features/day/data/speech_input.dart';
import 'package:atrium/features/day/domain/command.dart';
import 'package:atrium/features/day/domain/entry.dart';
import 'package:atrium/features/day/domain/reminder.dart';
import 'package:atrium/features/day/domain/timeline.dart';
import 'package:atrium/features/device/presentation/device_sheets.dart';
import 'package:atrium/features/device/presentation/device_widgets.dart';
import 'package:atrium/features/insights/domain/metrics_source.dart';
import 'package:atrium/features/workout/data/workout_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String entryIcon(EntryKind k) => switch (k) {
  EntryKind.note => 'note',
  EntryKind.meal => 'meal',
  EntryKind.medicine => 'pill',
  EntryKind.symptom => 'info',
  EntryKind.drink => 'cup',
};

String _icon(DayItem i) => switch (i.kind) {
  DayItemKind.entry => entryIcon(i.entry!.kind),
  DayItemKind.workout || DayItemKind.movement => 'effort',
  DayItemKind.woke => 'moon',
  DayItemKind.reminder => 'bell',
};

String clockOf(DateTime t) => clockLabel(minuteOf(t));

/// "Today", "Yesterday", "Tomorrow" or the date.
String dayName(DateTime d, DateTime now) {
  if (sameDay(d, now)) return 'Today';
  if (sameDay(d, DateTime(now.year, now.month, now.day - 1))) return 'Yesterday';
  if (sameDay(d, DateTime(now.year, now.month, now.day + 1))) return 'Tomorrow';
  return '${dow(d)} ${dayLabel(d)}${d.year == now.year ? '' : ' ${d.year}'}';
}

/// The way in: one line that opens the sheet to type or dictate.
class TellAtrium extends ConsumerWidget {
  const TellAtrium({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AtriumColors.of(context);
    return Semantics(
      button: true,
      label: 'Log something or set a reminder',
      child: Pressable(
        onTap: () => showTellSheet(context, ref),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 9, 9, 9),
          decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(Radii.pill)),
          child: Row(
            children: [
              Expanded(
                child: Text('Had lunch, took a pill, remind me\u2026', style: AtriumType.body(t.ink2), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: t.button, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: AIcon('plus', size: 20, color: t.buttonInk, stroke: 2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Say or type one sentence; what it will become shows before it is saved. [listen] starts the microphone at once.
Future<void> showTellSheet(BuildContext context, WidgetRef ref, {String initial = '', bool listen = false}) async {
  if (_TellSheetState.open) return; // a second double tap
  final done = await showModalBottomSheet<Command>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AtriumColors.of(context).bg,
    barrierColor: AtriumColors.of(context).scrim,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet))),
    builder: (_) => _TellSheet(initial: initial, listen: listen),
  );
  if (done == null || !context.mounted) return;
  await runCommand(context, ref, done);
}

/// Does what was said, and says what was done.
Future<void> runCommand(BuildContext context, WidgetRef ref, Command c) async {
  final day = ref.read(dayLogProvider.notifier);
  final now = ref.read(clockProvider)();
  switch (c) {
    case LogCommand():
      final e = day.log(c);
      if (context.mounted) showAtriumToast(context, '${e.kind.label} saved, ${dayName(e.at, now).toLowerCase()} at ${clockOf(e.at)}');
    case RemindCommand():
      final (:reminder, :allowed) = await day.remind(c);
      if (!context.mounted) return;
      final due = reminder.next(now, mealMinute: day.mealMinute);
      showAtriumToast(
        context,
        allowed && due != null
            ? 'Reminder set, ${dayName(due, now).toLowerCase()} at ${clockOf(due)}'
            : 'Saved, but notifications are off. Turn them on in your phone\u2019s settings.',
      );
    case RemindWhenCommand():
      final at = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))), helpText: 'When?');
      if (at == null || !context.mounted) return;
      var t = DateTime(now.year, now.month, now.day, at.hour, at.minute);
      if (!t.isAfter(now)) t = DateTime(now.year, now.month, now.day + 1, at.hour, at.minute);
      await runCommand(context, ref, RemindCommand(c.text, at: t));
    case WorkoutCommand():
      ref.read(workoutProvider.notifier).start(c.sport);
      context.pushDetail('/workout');
    case HandOffCommand():
      final ok = await ref.read(handOffProvider).open(c);
      if (!ok && context.mounted) showAtriumToast(context, 'No app on this phone could open that.');
  }
}

class _TellSheet extends ConsumerStatefulWidget {
  const _TellSheet({required this.initial, required this.listen});
  final String initial;
  final bool listen;

  @override
  ConsumerState<_TellSheet> createState() => _TellSheetState();
}

class _TellSheetState extends ConsumerState<_TellSheet> {
  late final TextEditingController _text = TextEditingController(text: widget.initial);
  final _focus = FocusNode();
  StreamSubscription<(String, bool)>? _words;
  late final SpeechInput? _speech = ref.read(speechInputProvider);
  bool _listening = false;
  String? _why;

  /// Whether a sheet is on screen.
  static bool open = false;

  @override
  void initState() {
    super.initState();
    open = true;
    if (widget.listen && _speech != null) {
      unawaited(_listen());
    } else {
      _focus.requestFocus();
    }
  }

  Future<void> _listen() async {
    final speech = _speech;
    if (speech == null || _listening) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _listening = true;
      _why = null;
    });
    // What was typed stays in front of what is said.
    final before = _text.text.trim();
    unawaited(_words?.cancel());
    _words = speech.words.listen((w) {
      if (!mounted || !_listening) return;
      setState(() {
        if (w.$1.isNotEmpty) _text.text = before.isEmpty ? w.$1 : '$before ${w.$1}';
        if (w.$2) {
          _listening = false;
          if (w.$1.isEmpty) _why = 'Nothing heard. Try again with the microphone, or type.';
        }
      });
    });
    final no = await speech.listen();
    if (no == null || !mounted) return;
    setState(() {
      _listening = false;
      _why = no == 'denied'
          ? 'Atrium may not use the microphone. Allow it in your phone\u2019s settings, or type.'
          : 'This phone can\u2019t turn speech into text offline. Type, or use the microphone on your keyboard.';
    });
    _focus.requestFocus();
  }

  Future<void> _stopListening() async {
    await _speech?.stop();
    if (mounted) setState(() => _listening = false);
  }

  @override
  void dispose() {
    open = false;
    if (_listening) unawaited(_speech?.stop());
    unawaited(_words?.cancel());
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  Command? get _command => parseCommand(_text.text, ref.read(clockProvider)());

  String _reading(Command? c) {
    final now = ref.read(clockProvider)();
    String when(DateTime t) => '${dayName(t, now)} at ${clockOf(t)}';
    return switch (c) {
      null => 'Say what happened, or start with \u201cremind me\u201d.',
      LogCommand() => '${c.kind.label} \u00b7 ${when(c.at)}',
      RemindCommand(:final at?) => 'Reminder \u00b7 ${when(at)}',
      RemindCommand(:final dailyMinute?) => 'Reminder \u00b7 every day at ${clockLabel(dailyMinute)}',
      RemindCommand(:final meal) => 'Reminder \u00b7 every day with ${meal!.name}, about ${clockLabel(ref.read(dayLogProvider.notifier).mealMinute(meal))}',
      RemindWhenCommand() => 'Reminder \u00b7 you choose the time next',
      WorkoutCommand() => 'Start a workout \u00b7 ${c.sport}',
      MessageCommand(otherApp: true) => 'Message to ${c.to} \u00b7 pick the app next. Nothing is sent until you press Send there.',
      MessageCommand() => 'Message to ${c.to} \u00b7 opens Messages. Nothing is sent until you press Send there.',
      SearchCommand() => 'Web search \u00b7 opens your browser',
      AskCommand() => 'Question \u00b7 pick an AI app next. Atrium adds none of your readings.',
    };
  }

  void _done() {
    final c = _command;
    if (c != null) Navigator.pop(context, c);
  }

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    final c = _command;
    // Above the keyboard, or above the tab bar when there is none (dictation, a hardware keyboard).
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.xl,
        Space.l,
        Space.xl,
        math.max(MediaQuery.viewInsetsOf(context).bottom, MediaQuery.paddingOf(context).bottom) + Space.l,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _text,
            focusNode: _focus,
            readOnly: _listening,
            minLines: 1,
            maxLines: 4,
            maxLength: 280,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _done(),
            style: AtriumType.serifAt(24, color: t.ink, height: 1.25),
            cursorColor: t.ink,
            decoration: InputDecoration(
              border: InputBorder.none,
              counterText: '',
              hintText: _listening ? 'Listening\u2026' : 'What happened?',
              hintStyle: AtriumType.serifAt(24, color: t.ink3, height: 1.25),
            ),
          ),
          const SizedBox(height: Space.s),
          Text(_why != null && c == null ? _why! : _reading(c), style: AtriumType.secondary(t.ink2)),
          const SizedBox(height: Space.l),
          Row(
            children: [
              if (_speech != null) ...[
                Semantics(
                  button: true,
                  label: _listening ? 'Stop listening' : 'Speak',
                  child: Pressable(
                    onTap: () => unawaited(_listening ? _stopListening() : _listen()),
                    child: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: _listening ? t.button : t.track),
                      alignment: Alignment.center,
                      child: AIcon(_listening ? 'stop' : 'mic', size: 21, color: _listening ? t.buttonInk : t.ink),
                    ),
                  ),
                ),
                const SizedBox(width: Space.m),
              ],
              Expanded(
                child: PrimaryButton(switch (c) {
                  WorkoutCommand() => 'Start',
                  HandOffCommand() => 'Open',
                  _ => 'Save',
                }, onPressed: c == null ? null : _done),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The items of a day down one line, earliest first.
class DayLine extends StatelessWidget {
  const DayLine(this.items, {this.onTap, super.key});
  final List<DayItem> items;
  final void Function(DayItem)? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return Padding(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (n, i) in items.indexed)
            InkWell(
              onTap: onTap == null ? null : () => onTap!(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.xs),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 46,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 13),
                          child: Text(
                            clockOf(i.at),
                            style: AtriumType.secondary(t.ink2).copyWith(fontSize: 13.5, fontFeatures: const [FontFeature.tabularFigures()]),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 30,
                        child: Column(
                          children: [
                            Container(width: 1, height: 10, color: n == 0 ? Colors.transparent : t.hair),
                            AIcon(_icon(i), size: 17, color: i.kind == DayItemKind.reminder ? t.ink3 : t.ink2),
                            Expanded(
                              child: Container(width: 1, margin: const EdgeInsets.only(top: 3), color: n == items.length - 1 ? Colors.transparent : t.hair),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: Space.s),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(i.title, style: AtriumType.body(i.kind == DayItemKind.reminder ? t.ink2 : t.ink)),
                              if (i.detail != null) Text(i.detail!, style: AtriumType.caption(t.ink2)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Change the kind or time of an entry, or delete it.
Future<void> showEntrySheet(BuildContext context, WidgetRef ref, Entry entry) {
  final day = ref.read(dayLogProvider.notifier);
  return showAtriumSheet<void>(
    context,
    title: entry.text,
    content: StatefulBuilder(
      builder: (context, setState) {
        final e = ref.read(dayLogProvider).entries.where((x) => x.id == entry.id).firstOrNull ?? entry;
        final now = ref.read(clockProvider)();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                for (final k in EntryKind.values)
                  _Choice(
                    k.label,
                    selected: k == e.kind,
                    onTap: () => setState(() => day.putEntry(e.copyWith(kind: k))),
                  ),
              ],
            ),
            const SizedBox(height: Space.l),
            ListGroup(
              children: [
                ListRow(
                  title: 'Time',
                  value: '${dayName(e.at, now)}, ${clockOf(e.at)}',
                  chevron: true,
                  onTap: () async {
                    final p = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(e.at));
                    if (p == null || !context.mounted) return;
                    final at = DateTime(e.at.year, e.at.month, e.at.day, p.hour, p.minute);
                    setState(() => day.putEntry(e.copyWith(at: at.isAfter(now) ? now : at)));
                  },
                ),
              ],
            ),
          ],
        );
      },
    ),
    actions: (sheet) => [
      PrimaryButton('Done', onPressed: () => Navigator.pop(sheet)),
      DangerButton(
        'Delete',
        onPressed: () {
          Navigator.pop(sheet);
          day.removeEntry(entry.id);
        },
      ),
    ],
  );
}

Future<void> showReminderSheet(BuildContext context, WidgetRef ref, Reminder r) => showAtriumSheet<void>(
  context,
  title: r.text,
  paragraphs: [reminderLine(ref, r)],
  actions: (sheet) => [
    PrimaryButton('Keep it', onPressed: () => Navigator.pop(sheet)),
    DangerButton(
      'Delete reminder',
      onPressed: () {
        Navigator.pop(sheet);
        ref.read(dayLogProvider.notifier).removeReminder(r.id);
      },
    ),
  ],
);

/// "Every day with dinner, about 20:00", "Every day at 09:00", "Tomorrow at 08:00".
String reminderLine(WidgetRef ref, Reminder r) {
  final now = ref.read(clockProvider)();
  final meal = r.meal;
  if (meal != null) return 'Every day with ${meal.name}, about ${clockLabel(ref.read(dayLogProvider.notifier).mealMinute(meal))}';
  final daily = r.dailyMinute;
  return daily != null ? 'Every day at ${clockLabel(daily)}' : '${dayName(r.at!, now)} at ${clockOf(r.at!)}';
}

class _Choice extends StatelessWidget {
  const _Choice(this.label, {required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoicePill(label, selected: selected, onTap: onTap);
}

/// One of a few choices, as a pill.
class ChoicePill extends StatelessWidget {
  const ChoicePill(this.label, {required this.selected, required this.onTap, super.key});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          decoration: BoxDecoration(color: selected ? t.button : t.card, borderRadius: BorderRadius.circular(Radii.pill)),
          child: Text(label, style: AtriumType.secondary(selected ? t.buttonInk : t.ink).copyWith(fontWeight: FontWeight.w500)),
        ),
      ),
    );
  }
}
