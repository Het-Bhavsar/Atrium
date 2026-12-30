// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/core/widgets/keep_awake.dart';
import 'package:atrium/core/widgets/scaffolds.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/presentation/day_widgets.dart';
import 'package:atrium/features/device/presentation/device_sheets.dart';
import 'package:atrium/features/device/presentation/device_widgets.dart';
import 'package:atrium/features/insights/domain/scores.dart';
import 'package:atrium/features/workout/data/workout_provider.dart';
import 'package:atrium/features/workout/domain/fitness.dart';
import 'package:atrium/features/workout/domain/workout_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const List<String> sports = ['Workout', 'Run', 'Walk', 'Ride', 'Strength', 'Yoga', 'Row', 'Hike'];

String clockSeconds(int s) {
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final ss = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

/// Workouts (#30, #31): choose, train with the live pulse, and see how fast the heart settles. Red: the effort colour.
class WorkoutView extends ConsumerWidget {
  const WorkoutView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(workoutProvider);
    final page = PlainPage(
      title: run?.sport ?? 'Workouts',
      back: 'Today',
      children: run == null
          ? _before(context, ref)
          : run.ended
          ? _after(context, ref, run)
          : _during(context, ref, run),
    );
    // Until the recovery minute is over.
    return run == null || run.recoveryLeft == 0 ? page : KeepAwake(child: page);
  }

  List<Widget> _before(BuildContext context, WidgetRef ref) {
    final t = AtriumColors.of(context);
    final body = ref.watch(bodyProvider);
    final log = ref.watch(dayLogProvider);
    final goal = ref.watch(weekGoalProvider);
    final now = ref.watch(clockProvider)();
    final v = body.vo2Max;
    return [
      Wrap(
        spacing: Space.s,
        runSpacing: Space.s,
        children: [for (final s in sports) ChoicePill(s, selected: false, onTap: () => ref.read(workoutProvider.notifier).start(s))],
      ),
      const FootNote('Tap one to start. Keep Atrium open so it can follow your pulse.'),
      const SectionHeader('This week'),
      AtriumCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BigValue('${goal.done}', goal.goal == 0 ? (goal.done == 1 ? 'day' : 'days') : 'of ${goal.goal} days'),
            if (goal.goal > 0) ...[const SizedBox(height: Space.m), Meter(goal.done / goal.goal, color: t.effort)],
            const SizedBox(height: Space.l),
            Row(
              children: [
                Expanded(child: Text('Goal', style: AtriumType.body(t.ink))),
                _Step('\u2212', label: 'Fewer days', onTap: () => ref.read(dayLogProvider.notifier).setGoal(goal.goal - 1)),
                SizedBox(
                  width: 74,
                  child: Text(goal.goal == 0 ? 'None' : '${goal.goal} a week', textAlign: TextAlign.center, style: AtriumType.secondary(t.ink)),
                ),
                _Step('+', label: 'More days', onTap: () => ref.read(dayLogProvider.notifier).setGoal(goal.goal + 1)),
              ],
            ),
          ],
        ),
      ),
      const SectionHeader('Fitness'),
      ReadingList([Reading('VO\u2082 max', v == null ? '\u2013' : '${v.round()}', unit: 'ml/kg/min', note: 'Estimate', color: t.effort)]),
      FootNote(
        v != null
            ? 'Worked out from your age and usual resting heart rate. A lab test can differ by several points.'
            : body.age == null
            ? 'Add your age in Settings to see an estimate.'
            : 'Appears after your first nights, from your resting heart rate.',
      ),
      if (log.workouts.isNotEmpty) ...[
        const SectionHeader('Earlier'),
        ListGroup(
          children: [
            for (final w in log.workouts.reversed.take(30))
              ListRow(
                title: w.sport,
                subtitle: '${dayName(w.start, now)}, ${clockOf(w.start)} \u00b7 ${clockSeconds(w.seconds)}',
                value: w.averageBpm == null ? null : '${w.averageBpm} bpm',
                chevron: true,
                onTap: () => _showWorkout(context, ref, w),
              ),
          ],
        ),
      ],
    ];
  }

  List<Widget> _during(BuildContext context, WidgetRef ref, WorkoutRun run) {
    final t = AtriumColors.of(context);
    final body = ref.watch(bodyProvider);
    final bpm = run.bpm;
    final z = bpm == null ? -1 : zoneOf(bpm.toDouble(), rest: body.restingBpm, max: body.maxBpm);
    final v = body.vo2Max;
    final kcal = energyKcal(run.beats, run.seconds, body);
    return [
      Center(
        child: Text(
          clockSeconds(run.second),
          style: AtriumType.serifAt(30, color: t.ink2).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ),
      const SizedBox(height: Space.l),
      Center(child: BigValue(bpm == null ? '\u2013' : '$bpm', 'bpm', size: 104, color: t.effort)),
      const SizedBox(height: Space.s),
      Center(
        child: Text(
          bpm == null
              ? 'No pulse from the pod yet'
              : z < 0
              ? 'Warming up'
              : effortZones[z].$1,
          style: AtriumType.body(t.ink2),
        ),
      ),
      const SizedBox(height: Space.xxl),
      _ZoneBar(active: z),
      const SizedBox(height: Space.l),
      ReadingList([
        if (v != null)
          Reading(
            'Oxygen use now',
            bpm == null ? '\u2013' : '${liveVo2(bpm.toDouble(), rest: body.restingBpm, max: body.maxBpm, vo2Max: v).round()}',
            unit: 'ml/kg/min',
            note: 'Estimate, of ${v.round()} at your most',
          ),
        if (kcal != null) Reading('Energy', '$kcal', unit: 'kcal', note: 'Estimate'),
      ]),
      const SizedBox(height: Space.xxl),
      PrimaryButton('End', onPressed: ref.read(workoutProvider.notifier).end),
    ];
  }

  List<Widget> _after(BuildContext context, WidgetRef ref, WorkoutRun run) {
    final t = AtriumColors.of(context);
    final saved = ref.watch(dayLogProvider).workouts.where((w) => w.id == run.id).firstOrNull;
    final left = run.recoveryLeft;
    return [
      if (saved?.recoveryBpm == null && left > 0) ...[
        AtriumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Stand still for a minute', style: AtriumType.serifAt(24, color: t.ink)),
              const SizedBox(height: 6),
              Text('Atrium is watching how fast your heart settles. $left s left.', style: AtriumType.secondary(t.ink2)),
              const SizedBox(height: Space.m),
              Meter(1 - left / recoverySeconds, color: t.effort),
              const SizedBox(height: Space.m),
              BigValue(run.bpm == null ? '\u2013' : '${run.bpm}', 'bpm', color: t.effort),
            ],
          ),
        ),
        const SizedBox(height: Space.m),
      ],
      if (saved != null) _Summary(saved),
      const SizedBox(height: Space.xl),
      PrimaryButton('Done', onPressed: ref.read(workoutProvider.notifier).close),
    ];
  }

  static Future<void> _showWorkout(BuildContext context, WidgetRef ref, WorkoutSession w) => showAtriumSheet<void>(
    context,
    title: w.sport,
    paragraphs: ['${dayName(w.start, ref.read(clockProvider)())}, ${clockOf(w.start)}'],
    content: _Summary(w),
    actions: (sheet) => [
      PrimaryButton('Done', onPressed: () => Navigator.pop(sheet)),
      DangerButton(
        'Delete',
        onPressed: () {
          Navigator.pop(sheet);
          ref.read(dayLogProvider.notifier).removeWorkout(w.id);
        },
      ),
    ],
  );
}

class _Summary extends ConsumerWidget {
  const _Summary(this.w);
  final WorkoutSession w;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AtriumColors.of(context);
    final z = zoneSeconds(w.beats, w.seconds, ref.watch(bodyProvider));
    final most = z.reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReadingList([
          Reading('Time', clockSeconds(w.seconds)),
          if (w.averageBpm != null) Reading('Average', '${w.averageBpm}', unit: 'bpm', color: t.effort),
          if (w.maxBpm != null) Reading('Highest', '${w.maxBpm}', unit: 'bpm', color: t.effort),
          if (w.recoveryBpm != null) Reading('Heart settled by', '${w.recoveryBpm}', unit: 'bpm', note: 'In the first minute after'),
          if (w.kcal != null) Reading('Energy', '${w.kcal}', unit: 'kcal', note: 'Estimate'),
        ]),
        if (most > 0) ...[
          const SizedBox(height: Space.m),
          AtriumCard(
            child: Column(
              children: [
                for (final (i, s) in z.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                    child: Row(
                      children: [
                        SizedBox(width: 62, child: Text(effortZones[i].$1, style: AtriumType.secondary(t.ink))),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Meter(s / most, color: t.effort.withValues(alpha: 0.35 + 0.65 * (i + 1) / effortZones.length), height: 8),
                        ),
                        SizedBox(
                          width: 64,
                          child: Text(clockSeconds(s), textAlign: TextAlign.right, style: AtriumType.secondary(t.ink2)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The five zones, the one in use filled.
class _ZoneBar extends StatelessWidget {
  const _ZoneBar({required this.active});
  final int active;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return Row(
      children: [
        for (var i = 0; i < effortZones.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: Motion.of(context, Motion.meter),
                    height: 8,
                    decoration: BoxDecoration(color: i == active ? t.effort : t.track, borderRadius: BorderRadius.circular(4)),
                  ),
                  const SizedBox(height: 6),
                  Text(effortZones[i].$1, style: AtriumType.caption(i == active ? t.ink : t.ink3)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.sign, {required this.label, required this.onTap});
  final String sign;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Pressable(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: t.track, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(sign, style: AtriumType.serifAt(20, color: t.ink, height: 1)),
        ),
      ),
    );
  }
}
