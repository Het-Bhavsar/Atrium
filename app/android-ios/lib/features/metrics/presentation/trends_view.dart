// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:atrium/core/app_state.dart';
import 'package:atrium/core/routes/app_router.dart';
import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/util/format.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/core/widgets/graphics.dart';
import 'package:atrium/core/widgets/scaffolds.dart';
import 'package:atrium/features/insights/data/metrics_provider.dart';
import 'package:atrium/features/insights/domain/metrics.dart';
import 'package:atrium/features/insights/domain/story.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Trends tab (#7): the chosen range as a colonnade, one column a day (a week, over six months), then its averages.
class TrendsView extends ConsumerStatefulWidget {
  const TrendsView({super.key});

  @override
  ConsumerState<TrendsView> createState() => _TrendsViewState();
}

class _TrendsViewState extends ConsumerState<TrendsView> {
  Metric _metric = Metric.recovery;

  static const _names = {Metric.recovery: 'Recovery', Metric.sleepScore: 'Sleep', Metric.effort: 'Effort', Metric.rhr: 'Heart', Metric.hrv: 'HRV'};

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStateProvider);
    final d = ref.watch(metricsProvider);
    final t = AtriumColors.of(context);

    if (s.data == DataState.empty || d.isEmpty) {
      return PlainPage(
        title: 'Trends',
        children: [
          const SizedBox(height: Space.xl),
          const Colonnade(values: [0.34, 0.5, 0.42, 0.6, 0.52, 0.7, 0.62], color: null, height: 220),
          const SizedBox(height: Space.xxl),
          Text('Trends need a few days', style: AtriumType.serifAt(27, color: t.ink)),
          const SizedBox(height: Space.s),
          Text("After a week of wear you'll see how your nights and days are changing.", style: AtriumType.body(t.ink2)),
        ],
      );
    }

    final range = s.ranges['trends'] ?? Range.month;
    final k = switch (range) {
      Range.week => 7,
      Range.month => 30,
      Range.sixMonths => d.days.length,
    };
    final sl = d.days.sublist((d.days.length - k).clamp(0, d.days.length));
    double mean(Metric m) => sl.isEmpty ? 0 : sl.map((x) => x.value(m)).fold(0.0, (a, b) => a + b) / sl.length;
    List<double> spark(Metric m) => [for (final p in d.series(m, range).points) p.value];
    final ur = d.usual[Metric.rhr]!;
    final uh = d.usual[Metric.hrv]!;
    final evt = s.isEvt;
    final metric = evt ? Metric.rhr : _metric;
    final colour = switch (metric) {
      Metric.sleepScore => t.sleep,
      Metric.effort => t.effort,
      _ => t.green,
    };

    _TrendRow row(String icon, Color color, String name, String value, String route, Metric m, [(double, double)? band]) =>
        _TrendRow(icon: icon, color: color, name: name, value: value, values: spark(m), band: band, onTap: () => context.pushDetail(route));

    return PlainPage(
      title: switch (range) {
        Range.week => 'Seven days',
        Range.month => 'Thirty days',
        Range.sixMonths => 'Six months',
      },
      children: [
        if (!evt)
          _Words(
            names: [for (final n in _names.values) n],
            index: _names.keys.toList().indexOf(metric),
            onChanged: (i) => setState(() => _metric = _names.keys.elementAt(i)),
          ),
        _TrendColumns(
          key: ValueKey(range),
          series: d.series(metric, range),
          color: colour,
          unit: switch (metric) {
            Metric.rhr => 'bpm at rest',
            Metric.hrv => 'ms',
            _ => '',
          },
          name: _names[metric]!,
        ),
        const SizedBox(height: Space.xl),
        Segmented<Range>(
          values: Range.values,
          labels: [for (final r in Range.values) r.long],
          selected: range,
          onChanged: (r) => ref.read(appStateProvider.notifier).setRange('trends', r),
        ),
        if (!evt)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 34, 4, 0),
            child: Text(
              story(
                d,
                demo: 'HRV has been above your usual for six nights, after a steady month.',
                real: () => 'Averages from the ${d.days.length} days synced so far.',
              ),
              style: AtriumType.serifAt(27, color: t.ink, height: 1.22),
            ),
          ),
        const SectionHeader('Averages'),
        ListGroup(
          children: [
            if (!evt) row('balance', t.balance, 'Recovery', '${mean(Metric.recovery).round()}', '/recovery', Metric.recovery),
            if (!evt) row('moon', t.sleep, 'Time asleep', hm(mean(Metric.sleepMin)), '/sleep', Metric.sleepMin),
            if (!evt) row('effort', t.effort, 'Effort', '${mean(Metric.effort).round()}', '/effort', Metric.effort),
            row('heart', t.heart, 'Resting heart rate', '${mean(Metric.rhr).round()} bpm', '/heart', Metric.rhr, (ur.lo, ur.hi)),
            if (!evt) row('hrv', t.green, 'HRV', '${mean(Metric.hrv).round()} ms', '/heart', Metric.hrv, (uh.lo, uh.hi)),
            row('temp', t.ink, 'Skin temperature', '${signed1(mean(Metric.temp))} °C from usual', '/temperature', Metric.temp, (-0.3, 0.3)),
            if (!evt) row('effort', t.effort, 'Active minutes', '${mean(Metric.active).round()} a day', '/effort', Metric.active),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, Space.m, 4, 0),
          child: Text('Shaded bands show your usual range over the previous 30 days.', style: AtriumType.secondary(t.ink2)),
        ),
      ],
    );
  }
}

/// The metric names as large serif words; the chosen one is ink.
class _Words extends StatelessWidget {
  const _Words({required this.names, required this.index, required this.onChanged});
  final List<String> names;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          for (final (i, n) in names.indexed)
            Semantics(
              button: true,
              selected: i == index,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (i != index) HapticFeedback.selectionClick();
                  onChanged(i);
                },
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 10, right: 10, top: 6),
                  child: AnimatedDefaultTextStyle(
                    duration: Motion.of(context, Motion.fade),
                    style: AtriumType.serifAt(25, color: i == index ? t.ink : t.ink3),
                    child: Text(n),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The columns with the touched one's value large above them. Slide across to read each.
class _TrendColumns extends StatefulWidget {
  const _TrendColumns({required this.series, required this.color, required this.unit, required this.name, super.key});
  final Series series;
  final Color color;
  final String unit;
  final String name;

  @override
  State<_TrendColumns> createState() => _TrendColumnsState();
}

class _TrendColumnsState extends State<_TrendColumns> {
  int? _pick;

  void _touch(double x, double width) {
    final n = widget.series.points.length;
    if (n == 0) return;
    final i = (x / width * n).floor().clamp(0, n - 1);
    if (i == _pick) return;
    HapticFeedback.selectionClick();
    setState(() => _pick = i);
  }

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    final pts = widget.series.points;
    if (pts.isEmpty) return const SizedBox(height: 200);
    final i = (_pick ?? pts.length - 1).clamp(0, pts.length - 1);
    final known = [
      for (final p in pts)
        if (p.value > 0) p.value,
    ];
    final lo = known.isEmpty ? 0.0 : known.reduce(math.min);
    final hi = known.isEmpty ? 1.0 : known.reduce(math.max);
    final value = pts[i].value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Space.l),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(end: value),
              duration: Motion.of(context, const Duration(milliseconds: 420)),
              curve: Motion.ease,
              builder: (_, v, _) => Text(
                value <= 0 ? '–' : '${v.round()}',
                style: AtriumType.serifAt(
                  104,
                  weight: 300,
                  color: t.ink,
                  height: 0.95,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()]),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                [if (widget.unit.isNotEmpty) widget.unit, if (_pick == null) 'latest' else pts[i].label].join(', '),
                style: AtriumType.secondary(t.ink2).copyWith(fontSize: 15),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.m),
        LayoutBuilder(
          builder: (context, box) => Semantics(
            label: '${widget.name}, ${pts.length} columns, ${pts[i].label} ${value.round()}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) => _touch(e.localPosition.dx, box.maxWidth),
              onHorizontalDragStart: (e) => _touch(e.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (e) => _touch(e.localPosition.dx, box.maxWidth),
              onHorizontalDragEnd: (_) => setState(() => _pick = null),
              onHorizontalDragCancel: () {},
              child: Colonnade(
                values: [for (final p in pts) p.value <= 0 ? 0 : 0.18 + (hi - lo < 1e-6 ? 0.4 : (p.value - lo) / (hi - lo) * 0.8)],
                color: widget.color,
                selected: i,
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.s),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(pts.first.label, style: AtriumType.caption(t.ink2)),
            Text(pts.last.label, style: AtriumType.caption(t.ink2)),
          ],
        ),
      ],
    );
  }
}

/// A row of arch-topped columns that rise one after another. [color] null: waiting, in grey.
class Colonnade extends StatefulWidget {
  const Colonnade({required this.values, required this.color, this.selected, this.height = 270, super.key});
  final List<double> values;
  final Color? color;
  final int? selected;
  final double height;

  @override
  State<Colonnade> createState() => _ColonnadeState();
}

class _ColonnadeState extends State<Colonnade> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late List<double> _from = List.filled(widget.values.length, 0);

  List<double> get _shown => [for (var i = 0; i < widget.values.length; i++) _at(i)];

  double _at(int i) {
    final n = widget.values.length;
    final f = ((_c.value * 1.45 - 0.45 * i / math.max(1, n - 1)).clamp(0.0, 1.0));
    return lerpDouble(_from[i], widget.values[i], Motion.ease.transform(f))!;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _c.value = 1;
    } else if (_c.status == AnimationStatus.dismissed) {
      _c.forward();
    }
  }

  @override
  void didUpdateWidget(Colonnade old) {
    super.didUpdateWidget(old);
    if (listEquals(old.values, widget.values)) return;
    if (old.values.length != widget.values.length) {
      _from = List.filled(widget.values.length, 0);
    } else {
      final n = old.values.length;
      _from = [
        for (var i = 0; i < n; i++)
          lerpDouble(_from[i], old.values[i], Motion.ease.transform((_c.value * 1.45 - 0.45 * i / math.max(1, n - 1)).clamp(0.0, 1.0)))!,
      ];
    }
    Motion.reduced(context) ? _c.value = 1 : _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: widget.color ?? t.ink3),
        duration: Motion.of(context, const Duration(milliseconds: 500)),
        builder: (_, c, _) => AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(painter: _ColonnadePainter(_shown, c!, widget.selected, t.ink)),
        ),
      ),
    );
  }
}

class _ColonnadePainter extends CustomPainter {
  _ColonnadePainter(this.values, this.color, this.selected, this.floor);
  final List<double> values;
  final Color color;
  final int? selected;
  final Color floor;

  @override
  void paint(Canvas canvas, Size s) {
    final n = values.length;
    final gap = n > 14 ? 3.0 : 8.0;
    final w = (s.width - gap * (n - 1)) / n;
    for (var i = 0; i < n; i++) {
      final h = values[i] * s.height;
      if (h <= 0) continue;
      final r = Radius.circular(math.min(w / 2, h));
      canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(i * (w + gap), s.height - h, w, h), topLeft: r, topRight: r),
        Paint()..color = color.withValues(alpha: i == selected ? 1 : 0.36),
      );
    }
    canvas.drawRect(Rect.fromLTWH(0, s.height - 1, s.width, 1), Paint()..color = floor);
  }

  @override
  bool shouldRepaint(_ColonnadePainter old) => !listEquals(old.values, values) || old.color != color || old.selected != selected;
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({required this.icon, required this.color, required this.name, required this.value, required this.values, required this.onTap, this.band});
  final String icon;
  final Color color;
  final String name;
  final String value;
  final List<double> values;
  final (double, double)? band;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
          child: Row(
            children: [
              SizedBox(width: 22, child: AIcon(icon, color: color)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: AtriumType.bodyStrong(t.ink)),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(value, style: AtriumType.secondary(t.ink2).copyWith(fontSize: 13.5, height: 1.38)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: 96,
                child: Sparkline(values: values, color: color, height: 28, band: band),
              ),
              const SizedBox(width: 14),
              AIcon('chev', size: 14, color: t.ink3, stroke: 2.2),
            ],
          ),
        ),
      ),
    );
  }
}
