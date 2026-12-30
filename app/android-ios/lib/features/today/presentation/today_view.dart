// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:math' as math;

import 'package:atrium/core/app_state.dart';
import 'package:atrium/core/config.dart';
import 'package:atrium/core/routes/app_router.dart';
import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/util/format.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/core/widgets/day_arch.dart';
import 'package:atrium/core/widgets/doorway.dart';
import 'package:atrium/core/widgets/graphics.dart';
import 'package:atrium/core/widgets/light.dart';
import 'package:atrium/core/widgets/scaffolds.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/domain/timeline.dart';
import 'package:atrium/features/day/presentation/day_widgets.dart';
import 'package:atrium/features/insights/data/metrics_provider.dart';
import 'package:atrium/features/insights/domain/metrics.dart';
import 'package:atrium/features/insights/domain/metrics_source.dart';
import 'package:atrium/features/insights/domain/story.dart';
import 'package:atrium/features/metrics/presentation/recovery_view.dart';
import 'package:atrium/features/pod/data/pod_session.dart';
import 'package:atrium/features/pod/domain/pod.dart';
import 'package:atrium/features/pod/domain/sync_age.dart';
import 'package:atrium/features/pod/presentation/sync_status.dart';
import 'package:atrium/features/workout/data/workout_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Today (#1, #3, #13): the day as an arch of light on graphite, then a doorway onto each reading.
class TodayView extends ConsumerStatefulWidget {
  const TodayView({super.key});

  @override
  ConsumerState<TodayView> createState() => _TodayViewState();
}

class _TodayViewState extends ConsumerState<TodayView> {
  final ScrollController _scroll = ScrollController();

  /// A minute of today the light should go to, from a tap on the day's line.
  final ValueNotifier<int?> _seek = ValueNotifier(null);

  @override
  void dispose() {
    _scroll.dispose();
    _seek.dispose();
    super.dispose();
  }

  void _show(DayItem i) {
    if (i.kind == DayItemKind.reminder) {
      context.pushDetail('/day');
      return;
    }
    if (Motion.reduced(context)) {
      _scroll.jumpTo(0);
    } else {
      unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 700), curve: Motion.ease));
    }
    _seek
      ..value = null
      ..value = _minuteOf(i.at);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStateProvider);
    final d = ref.watch(metricsProvider);
    final t = AtriumColors.of(context);
    final pod = ref.watch(podStatusProvider);
    final learning = s.data == DataState.learning;
    final empty = s.data == DataState.empty;
    final last = d.last;
    // Real builds: the age of the last sync, and a warning before the pod's log starts overwriting (#20).
    final lastSync = kRealData ? ref.watch(lastSyncProvider) : null;
    final now = DateTime.now();
    final overdue = kRealData && syncOverdue(lastSync, now);
    final syncedLine = kRealData
        ? Padding(
            padding: const EdgeInsets.only(bottom: Space.m),
            child: LastSyncedLine(lastSync: lastSync, now: now),
          )
        : null;

    final sentence = learning
        ? 'Your first Recovery score arrives after the third night.'
        : s.isEvt
        ? (pod.offSkin ? 'Put Atrium back on to keep measuring.' : 'Resting heart rate was ${last.rhr.round()} bpm last night, lower than your usual.')
        : story(
            d,
            demo: "You're well rested. HRV is above your usual and your resting heart rate is low.",
            real: () => d.recoveryParts?.score == null ? sleepStory(d) : recoveryStory(d.recoveryParts),
          );
    // Real builds: Heart Rate Measurement (0x2A37) while the app is in front; demo: the prototype's 62.
    final liveBpm = kRealData ? ref.watch(podSessionProvider.select((p) => p.liveBpm)) : 62;
    final live = pod.connected && !pod.offSkin && !pod.onPlinth && liveBpm != null;

    final header = Row(
      children: [
        Expanded(
          child: Text(
            '${_weekday(d.today)} ${d.today.day} ${_month(d.today)}',
            style: AtriumType.secondary(AtriumColors.onPhoto).copyWith(fontSize: 15, fontWeight: FontWeight.w500),
          ),
        ),
        PodChip(pod, onPhoto: true),
      ],
    );

    final hero = empty
        ? _EmptyHero(header: header)
        : DayArch(
            hr: d.hr24,
            restingBpm: last.rhr,
            seek: _seek,
            fallbackMinute: kRealData ? now.hour * 60 + now.minute : 0,
            spans: [
              if (d.inBed > 0) (from: d.bedMinute < 720 ? d.bedMinute : 0, to: d.wakeMinute, name: 'Asleep', asleep: true),
              for (final w in d.workouts) (from: w.startMinute, to: w.startMinute + w.minutes, name: w.kind, asleep: false),
              for (final w in ref.watch(dayLogProvider).workouts)
                if (sameDay(w.start, now)) (from: _minuteOf(w.start), to: _minuteOf(w.start) + w.seconds ~/ 60, name: w.sport, asleep: false),
            ],
            header: header,
            value: s.isEvt
                ? '${live ? liveBpm : last.rhr.round()}'
                : learning || last.recovery == 0
                ? '–'
                : '${last.recovery}',
            label: s.isEvt ? (live ? 'beats a minute, now' : 'resting beats a minute') : 'Recovery',
            hint: learning && !s.isEvt ? 'Learning your usual' : 'Drag the light through your day',
            onHome: () => context.pushDetail(s.isEvt ? '/heart' : '/recovery'),
          );

    final notices = <Widget>[
      if (overdue) SyncDueNotice(lastSync: lastSync!, now: now, onTap: () => context.go('/device')),
      if (!pod.connected)
        NoticeCard(
          icon: 'bt',
          title: "Atrium isn't connected",
          body: kRealData
              ? '${lastSyncedSentence(lastSync, now)}. Showing the readings saved on this phone. Tap to reconnect.'
              : pod.lastSync == 'not yet'
              ? 'Showing the readings saved on this phone. Tap to reconnect.'
              : 'Showing readings up to ${pod.lastSync}. Tap to reconnect.',
          onTap: () => context.go('/device'),
        ),
      if (pod.offSkin)
        NoticeCard(
          icon: 'signal',
          title: "Atrium isn't on your skin",
          body: 'Measuring is paused to save battery. It starts again when you put it back on.',
          onTap: () => context.go('/device'),
        ),
      if (pod.onPlinth)
        NoticeCard(
          icon: 'pad',
          title: 'Change your pad before you put it back on',
          body: 'The old pad comes off to charge. Next time, try your ${s.side.other.word} temporal region.',
          onTap: () => context.pushDetail('/pad'),
        )
      else if (!kRealData && pod.alert == PodAlert.sync)
        NoticeCard(
          icon: 'storage',
          iconColor: t.red,
          title: 'Sync soon',
          body: 'The pod is holding ${pod.hoursHeld} hours of readings and keeps about $podLogCapacityHours. Keep your phone nearby.',
          onTap: () => context.go('/device'),
        )
      else if (s.padHours >= 48)
        NoticeCard(
          icon: 'pad',
          title: 'Time for a fresh pad',
          body: "It's been 2 days. Switch to your ${s.side.other.word} temporal region this time.",
          onTap: () => context.pushDetail('/pad'),
        ),
    ];

    Doorway door(Light l, String value, String name, String path, [String unit = '']) => Doorway(
      key: ValueKey(l),
      light: l,
      levels: lightLevels(l, d),
      value: value,
      unit: unit,
      name: name,
      onOpen: (r) => context.pushDetail(path, from: r),
    );
    final doors = [
      if (!s.isEvt) door(Light.sleep, learning || last.sleepScore == 0 ? hmCompact(d.asleep) : '${last.sleepScore}', 'Sleep', '/sleep'),
      door(Light.heart, last.rhr > 0 ? '${last.rhr.round()}' : '–', 'Heart', '/heart', 'bpm'),
      if (!s.isEvt) door(Light.effort, '${last.effort}', 'Effort', '/effort'),
      door(Light.temperature, d.days.length < 2 && kRealData ? '–' : signed1(last.tempDelta), 'Skin temperature', '/temperature', '°C'),
    ];

    final body = <Widget>[
      if (!empty)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 26),
          child: Text(sentence, style: AtriumType.serifAt(27, color: t.ink, height: 1.22)),
        ),
      ?syncedLine,
      if (empty && overdue) SyncDueNotice(lastSync: lastSync!, now: now, onTap: () => context.go('/device')),
      if (empty) _EmptyBody(pod: pod) else ...notices,
      if (!empty && learning && !s.isEvt) const _Learning(),
      if (!empty) _Doors(doors),
      _YourDay(onItem: empty ? null : _show),
      FootNote('${kRealData ? lastSyncedSentence(lastSync, now) : 'Synced ${pod.lastSync}'} · For wellness, not medical use'),
    ];

    return Scaffold(
      backgroundColor: t.bg,
      body: GraphiteScroll(
        topHeight: DayArch.height - 28,
        child: RefreshIndicator(
          // Real builds: pull to sync the pod's log now (#20). Demo builds just settle.
          onRefresh: () async {
            if (kRealData) await ref.read(podSessionProvider.notifier).sync();
          },
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverList.list(
                children: [
                  hero,
                  Transform.translate(
                    offset: const Offset(0, -28),
                    child: Container(
                      decoration: BoxDecoration(
                        color: t.bg,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                      ),
                      padding: const EdgeInsets.fromLTRB(Space.gutter, 28, Space.gutter, 0),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
                    ),
                  ),
                ],
              ),
              SliverPadding(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + (empty ? 100 : 40))),
            ],
          ),
        ),
      ),
    );
  }

  static String _weekday(DateTime t) => const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][t.weekday - 1];
  static String _month(DateTime t) =>
      const ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'][t.month - 1];
}

int _minuteOf(DateTime t) => t.hour * 60 + t.minute;

/// Two columns of doorways, the right one a step lower.
class _Doors extends StatelessWidget {
  const _Doors(this.doors);
  final List<Widget> doors;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final side in const [0, 1]) ...[
        if (side == 1) const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: side * 34),
            child: Column(
              children: [for (var i = side; i < doors.length; i += 2) Padding(padding: const EdgeInsets.only(bottom: 14), child: doors[i])],
            ),
          ),
        ),
      ],
    ],
  );
}

class _Learning extends StatelessWidget {
  const _Learning();

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Learning your usual range', style: AtriumType.bodyStrong(t.ink))),
              Text('Night 2 of 3', style: AtriumType.secondary(t.ink2)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[if (i > 0) const SizedBox(width: 6), Expanded(child: Meter(i < 2 ? 1 : 0))],
            ],
          ),
          const SizedBox(height: 10),
          Text('Scores start tomorrow morning. Keep wearing it overnight.', style: AtriumType.secondary(t.ink2)),
        ],
      ),
    );
  }
}

/// Before the first night: the arch, waiting.
class _EmptyHero extends StatelessWidget {
  const _EmptyHero({required this.header});
  final Widget header;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    const white = AtriumColors.onPhoto;
    return SizedBox(
      height: DayArch.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const LightCover(),
          Positioned(left: 22, right: 18, top: math.max(top, 24) + 2, child: header),
          Positioned(
            left: 0,
            right: 0,
            top: 158,
            child: Column(
              children: [
                Text('No readings yet', style: AtriumType.serifAt(32, color: white, height: 1.05)),
                const SizedBox(height: 10),
                SizedBox(
                  width: 232,
                  child: Text(
                    'Wear Atrium tonight. Your sleep and overnight heart readings appear here in the morning.',
                    textAlign: TextAlign.center,
                    style: AtriumType.secondary(white.withValues(alpha: 0.86)),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(width: 160, child: PrimaryButton('How to wear it', onPhoto: true, onPressed: () => context.push('/fit'))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The day so far (#28-#31): the way to add to it, its last items, and the workouts page.
class _YourDay extends ConsumerWidget {
  const _YourDay({this.onItem});

  /// Null: a tap opens the whole day.
  final void Function(DayItem)? onItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = ref.watch(dayLogProvider);
    final now = ref.watch(clockProvider)();
    final items = buildDay(
      now,
      now: now,
      entries: log.entries,
      workouts: log.workouts,
      reminders: log.reminders,
      metrics: ref.watch(metricsProvider),
      metricsDay: kRealData ? null : now,
    );
    final soFar = [
      for (final i in items)
        if (!i.at.isAfter(now)) i,
    ];
    final next = items.where((i) => i.at.isAfter(now)).firstOrNull;
    final shown = [...soFar.skip(soFar.length > 3 ? soFar.length - 3 : 0), ?next];
    final goal = ref.watch(weekGoalProvider);
    final run = ref.watch(workoutProvider.select((r) => r == null || r.ended ? null : r.sport));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader('Your day', trailing: 'See all', onTrailing: () => context.pushDetail('/day')),
        const TellAtrium(),
        const SizedBox(height: Space.m),
        if (shown.isNotEmpty) ...[DayLine(shown, onTap: onItem ?? (_) => context.pushDetail('/day')), const SizedBox(height: Space.m)],
        ListGroup(
          children: [
            ListRow(
              icon: 'effort',
              title: run == null ? 'Start a workout' : '$run in progress',
              subtitle: run != null ? 'Tap to see your pulse' : goal.nudge(now) ?? (goal.goal > 0 ? '${goal.done} of ${goal.goal} days this week' : null),
              chevron: true,
              onTap: () => context.pushDetail('/workout'),
            ),
          ],
        ),
      ],
    );
  }
}

class _EmptyBody extends StatelessWidget {
  const _EmptyBody({required this.pod});
  final PodStatus pod;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader('Before bed'),
      ListGroup(
        children: [
          pod.connected
              ? ListRow(
                  icon: 'bolt',
                  title: 'Pod charged',
                  subtitle: '${pod.batteryPercent}%, enough for about ${formatLife(MeasureMode.smart.lifeDays(pod.batteryPercent))}',
                  trailing: AIcon('check', size: 18, color: AtriumColors.of(context).green, stroke: 2.2),
                )
              : ListRow(
                  icon: 'bolt',
                  title: 'Charge the pod',
                  subtitle: 'Not connected. Set it on the Plinth, then open Device',
                  chevron: true,
                  onTap: () => context.go('/device'),
                ),
          ListRow(
            icon: 'pad',
            title: 'A fresh skin pad',
            subtitle: 'Change it at every charge or after 2 days',
            chevron: true,
            onTap: () => context.pushDetail('/pad'),
          ),
          const ListRow(
            icon: 'storage',
            title: 'Keep your phone in the room',
            subtitle: 'The pod holds about $podLogCapacityHours hours, so open Atrium each morning',
          ),
        ],
      ),
    ],
  );
}

/// [hr] on its 5-minute grid, from the first sample to the last: a slot with no sample (no pulse in that bin) is NaN,
/// which the line chart draws as a gap.
List<(int, double)> hr24Grid(List<HrSample> hr) {
  if (hr.isEmpty) return const [];
  final by = {for (final p in hr) p.minute: p.bpm.toDouble()};
  return [for (var m = hr.first.minute; m <= hr.last.minute; m += 5) (m, by[m] ?? double.nan)];
}

/// Last 24 hours of heart rate, with last night shaded.
class Hr24Chart extends StatelessWidget {
  const Hr24Chart({required this.data, this.height = 170, super.key});
  final MetricsSource data;
  final double height;

  @override
  Widget build(BuildContext context) {
    final grid = hr24Grid(data.hr24);
    final minutes = [for (final (m, _) in grid) m];
    final sStart = minutes.indexWhere((m) => m >= data.bedMinute - 1440);
    final sEnd = minutes.indexWhere((m) => m >= data.wakeMinute);
    final xl = <(int, String)>[
      for (var i = 5; i < minutes.length - 4; i++)
        if ((((minutes[i] % 1440) + 1440) % 1440) % 360 == 0) (i, '${((((minutes[i] % 1440) + 1440) % 1440) ~/ 60).toString().padLeft(2, '0')}:00'),
    ];
    return AtriumChart(
      points: [for (final (_, v) in grid) v],
      color: AtriumColors.of(context).heart,
      kind: ChartKind.line,
      height: height,
      xLabels: xl,
      shade: [if (sStart >= 0 && sEnd > sStart) (sStart, sEnd)],
      labels: [for (final m in minutes) clockLabel(m)],
      unit: 'bpm',
      semantics: 'Heart rate over the last 24 hours',
    );
  }
}
