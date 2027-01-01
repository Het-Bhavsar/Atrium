// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/core/config.dart';
import 'package:atrium/core/routes/app_router.dart';
import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/core/widgets/graphics.dart';
import 'package:atrium/core/widgets/scaffolds.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/domain/entry.dart';
import 'package:atrium/features/day/domain/timeline.dart';
import 'package:atrium/features/day/presentation/day_widgets.dart';
import 'package:atrium/features/insights/data/metrics_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Your day (#28, #29): everything on one line, a day at a time, with a way to look back through all of it.
class DayView extends ConsumerStatefulWidget {
  const DayView({super.key});

  @override
  ConsumerState<DayView> createState() => _DayViewState();
}

class _DayViewState extends ConsumerState<DayView> {
  final TextEditingController _search = TextEditingController();
  late DateTime _day;

  @override
  void initState() {
    super.initState();
    final n = ref.read(clockProvider)();
    _day = DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _move(int days) => setState(() => _day = DateTime(_day.year, _day.month, _day.day + days));

  Future<void> _pick(DateTime now) async {
    final d = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(2026), lastDate: DateTime(now.year, now.month, now.day + 365));
    if (d != null && mounted) setState(() => _day = d);
  }

  void _open(DayItem i) {
    if (i.entry != null) {
      showEntrySheet(context, ref, i.entry!);
    } else if (i.reminder != null) {
      showReminderSheet(context, ref, i.reminder!);
    } else if (i.kind == DayItemKind.woke) {
      context.pushDetail('/sleep');
    } else if (i.kind == DayItemKind.workout) {
      context.pushDetail('/workout');
    } else {
      context.pushDetail('/effort');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    final log = ref.watch(dayLogProvider);
    final now = ref.watch(clockProvider)();
    final items = buildDay(
      _day,
      now: now,
      entries: log.entries,
      workouts: log.workouts,
      reminders: log.reminders,
      metrics: ref.watch(metricsProvider),
      metricsDay: kRealData ? null : now,
    );
    final found = searchEntries(log.entries, _search.text);
    final searching = _search.text.trim().isNotEmpty;
    final eating = eatingWindow([
      for (final i in items)
        if (i.entry != null) i.entry!,
    ]);
    final reminders = [
      for (final r in log.reminders)
        if (r.next(now, mealMinute: ref.read(dayLogProvider.notifier).mealMinute) != null) r,
    ];
    return PlainPage(
      title: 'Your day',
      back: 'Today',
      children: [
        const TellAtrium(),
        const SizedBox(height: Space.m),
        Row(
          children: [
            _Arrow('back', label: 'Day before', onTap: () => _move(-1)),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _pick(now),
                child: Center(child: Text(dayName(_day, now), style: AtriumType.section(t.ink))),
              ),
            ),
            _Arrow('chev', label: 'Day after', onTap: () => _move(1)),
          ],
        ),
        const SizedBox(height: Space.m),
        if (items.isEmpty)
          AtriumCard(child: Text(_day.isAfter(now) ? 'Nothing planned.' : 'Nothing here yet.', style: AtriumType.body(t.ink2)))
        else
          DayLine(items, onTap: _open),
        if (eating != null) FootNote('First to last meal: ${eating.inHours} h ${eating.inMinutes % 60} min.'),
        if (reminders.isNotEmpty) ...[
          const SectionHeader('Reminders'),
          ListGroup(
            children: [
              for (final r in reminders)
                ListRow(icon: 'bell', title: r.text, subtitle: reminderLine(ref, r), chevron: true, onTap: () => showReminderSheet(context, ref, r)),
            ],
          ),
        ],
        const SectionHeader('Look back'),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          style: AtriumType.body(t.ink),
          cursorColor: t.ink,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Headache, magnesium, dinner\u2026',
            hintStyle: AtriumType.body(t.ink3),
            prefixIcon: Padding(
              padding: const EdgeInsets.all(13),
              child: AIcon('search', size: 18, color: t.ink2),
            ),
            filled: true,
            fillColor: t.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.card), borderSide: BorderSide.none),
          ),
        ),
        if (searching) ...[
          const SizedBox(height: Space.m),
          if (found.isEmpty)
            AtriumCard(child: Text('Nothing you logged matches.', style: AtriumType.body(t.ink2)))
          else ...[
            ListGroup(
              children: [
                for (final e in found.take(50))
                  ListRow(
                    icon: entryIcon(e.kind),
                    title: e.text,
                    subtitle: '${dayName(e.at, now)}, ${clockOf(e.at)}',
                    onTap: () => setState(() {
                      _day = DateTime(e.at.year, e.at.month, e.at.day);
                      _search.clear();
                      FocusScope.of(context).unfocus();
                    }),
                  ),
              ],
            ),
            FootNote('${found.length} ${found.length == 1 ? 'time' : 'times'}, last on ${dayLabelLong(found.first.at)}.'),
          ],
        ],
        const FootNote('Kept only on this phone.'),
      ],
    );
  }
}

String dayLabelLong(DateTime d) =>
    '${d.day} ${const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][d.month - 1]}';

class _Arrow extends StatelessWidget {
  const _Arrow(this.icon, {required this.label, required this.onTap});
  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Pressable(
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(child: AIcon(icon, size: 20, color: AtriumColors.of(context).ink2)),
      ),
    ),
  );
}
