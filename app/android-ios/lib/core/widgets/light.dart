// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:math' as math;

import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/features/insights/domain/metrics.dart';
import 'package:atrium/features/insights/domain/metrics_source.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// The five readings, each drawn as lines of light in its own way.
enum Light { recovery, sleep, heart, effort, temperature }

/// What [Light] draws, from the person's own readings. Empty when there are none.
List<double> lightLevels(Light light, MetricsSource d) {
  switch (light) {
    case Light.sleep:
      final total = d.inBed;
      if (total == 0) return const [];
      double depth(double minute) {
        var m = minute;
        for (final b in d.hypnogram) {
          if (m < b.minutes) {
            return switch (b.stage) {
              SleepStage.deep => 1,
              SleepStage.light => 0.6,
              SleepStage.rem => 0.36,
              SleepStage.awake => 0.1,
            };
          }
          m -= b.minutes;
        }
        return 0.1;
      }

      final raw = [for (var i = 0; i < 48; i++) depth((i + 0.5) / 48 * total)];
      return [for (var i = 0; i < 48; i++) (raw[i] * 2 + raw[math.max(0, i - 1)] + raw[math.min(47, i + 1)]) / 4];
    case Light.effort:
      final today = [
        for (final s in d.hr24)
          if (s.minute >= 0) s,
      ];
      if (today.isEmpty) return const [];
      final rest = d.last.rhr > 0 ? d.last.rhr : today.map((s) => s.bpm).reduce(math.min).toDouble();
      final top = math.max(rest + 60, today.map((s) => s.bpm).reduce(math.max).toDouble());
      final span = math.max(1, today.last.minute + 1);
      final slots = List.generate(45, (_) => <int>[]);
      for (final s in today) {
        slots[(s.minute * 45 ~/ span).clamp(0, 44)].add(s.bpm);
      }
      return [for (final xs in slots) xs.isEmpty ? 0.08 : (0.14 + (xs.reduce(math.max) - rest) / (top - rest) * 0.86).clamp(0.08, 1).toDouble()];
    case Light.heart:
      return d.last.rhr > 0 ? [d.last.rhr] : const [];
    case Light.temperature:
      return [for (final x in d.days.skip(math.max(0, d.days.length - 11))) (x.tempDelta / 0.6).clamp(-1, 1).toDouble()];
    case Light.recovery:
      return [for (final x in d.days.skip(math.max(0, d.days.length - 30))) x.recovery / 100];
  }
}

/// The reading drawn as light: grows in when it first shows, then breathes. Still when the system asks for less motion.
class LightFigure extends StatefulWidget {
  const LightFigure(this.light, this.levels, {this.delay = Duration.zero, super.key});
  final Light light;
  final List<double> levels;
  final Duration delay;

  @override
  State<LightFigure> createState() => _LightFigureState();
}

class _LightFigureState extends State<LightFigure> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _s = ValueNotifier(0);
  Ticker? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _ticker?.dispose();
      _ticker = null;
    } else if (_ticker == null) {
      _ticker = createTicker((e) => _s.value = e.inMicroseconds / 1e6);
      _ticker!.start();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _s.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _LightPainter(widget.light, widget.levels, _s, widget.delay.inMilliseconds / 1000, still: _ticker == null),
      ),
    ),
  );
}

double _easeOut(double t) => 1 - math.pow(1 - t, 3).toDouble();

class _LightPainter extends CustomPainter {
  _LightPainter(this.light, this.levels, this.time, this.delay, {required this.still}) : super(repaint: time);
  final Light light;
  final List<double> levels;
  final ValueNotifier<double> time;
  final double delay;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    if (levels.isEmpty) return;
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    final w = r / 100;
    final t = still ? 0.0 : time.value;
    final g = still ? 1.0 : ((time.value - delay) / 1.5).clamp(0.0, 1.0);
    if (g == 0) return;
    // Left to right: each line starts a little after the one before it.
    double grow(double f) => _easeOut((g * 1.7 - f * 0.7).clamp(0.0, 1.0));
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * w;
    final n = levels.length;
    switch (light) {
      case Light.sleep:
        final base = c.dy + r * 0.56;
        for (var i = 0; i < n; i++) {
          final x = c.dx + (i / (n - 1) - 0.5) * r * 1.62;
          final h = r * 1.12 * levels[i] * grow(i / (n - 1)) * (1 + 0.07 * math.sin(t / 1.5 + i * 0.22));
          line.shader = const LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0x1FB48CFF), Color(0xFFCDB2FF)],
          ).createShader(Rect.fromLTWH(x - w, base - h - 1, 2 * w, h + 1));
          canvas
            ..drawLine(Offset(x, base), Offset(x, base - h), line)
            ..drawCircle(Offset(x, base - h), 1.25 * w, Paint()..color = Colors.white);
        }
      case Light.heart:
        final beats = t / 60 * levels.first;
        final e = _easeOut(g);
        for (var k = 0; k < 5; k++) {
          final f = still ? (k + 0.6) / 5 : ((beats + k) % 5) / 5;
          final rad = r * (0.14 + 0.78 * f) * e;
          final m = 26 + (f * 46).round();
          line.color = AtriumColors.dark.green.withValues(alpha: (1 - f) * (f < 0.08 ? f / 0.08 : 1));
          final len = r * (0.05 + 0.05 * (1 - f));
          for (var i = 0; i < m; i++) {
            final d = Offset.fromDirection(i / m * 2 * math.pi + k * 0.3);
            canvas.drawLine(c + d * rad, c + d * (rad + len), line);
          }
        }
        final kick = still ? 0.0 : math.pow(1 - beats % 1, 3).toDouble();
        final dot = r * (0.085 + 0.03 * kick) * e;
        canvas.drawCircle(c, dot, Paint()..color = Colors.white);
      case Light.effort:
        final o = c + Offset(0, r * 0.58);
        for (var i = 0; i < n; i++) {
          final d = Offset.fromDirection(math.pi * (1.02 + i / (n - 1) * 0.96));
          final hot = ((levels[i] - 0.34) * 2).clamp(0.0, 1.0);
          final len = r * 0.86 * levels[i] * grow(i / (n - 1)) * (1 + 0.05 * math.sin(t / 0.42 + i * 1.3));
          line
            ..color = AtriumColors.dark.red.withValues(alpha: 0.45 + 0.55 * hot)
            ..strokeWidth = (1.8 + hot * 1.6) * w;
          canvas.drawLine(o + d * (r * 0.46), o + d * (r * 0.46 + len), line);
        }
      case Light.temperature:
        // One line a night, last night at the front (bottom); it lifts where the skin was warmer than usual.
        for (var k = 0; k < n; k++) {
          final f = n == 1 ? 0.0 : (n - 1 - k) / (n - 1);
          final y = c.dy + r * 0.56 - f * r * 1.12;
          final u0 = (y - c.dy) / (r * 0.98);
          final half = math.sqrt(math.max(0, 1 - u0 * u0)) * r * 0.82 * _easeOut(g);
          final path = Path();
          for (var i = 0; i <= 40; i++) {
            final u = i / 20 - 1;
            final fall = 1 - u * u;
            final v = y - levels[k] * r * 0.13 * fall + math.sin(u * 3.2 + t / 1.3 + k * 0.55) * r * 0.022 * fall;
            i == 0 ? path.moveTo(c.dx + u * half, v) : path.lineTo(c.dx + u * half, v);
          }
          canvas.drawPath(path, line..color = Colors.white.withValues(alpha: 0.95 - f * 0.62));
        }
      case Light.recovery:
        // The arch itself: a ray for each of the last thirty mornings, this morning last.
        final rad = r * 0.46;
        final leg = r * 0.42;
        final arc = math.pi * rad;
        final all = arc + 2 * leg;
        final o = c + Offset(0, r * 0.12);
        for (var i = 0; i < n; i++) {
          if (levels[i] <= 0) continue;
          var d = (n == 1 ? 1.0 : i / (n - 1)) * all;
          Offset at;
          Offset out;
          if (d < leg) {
            at = o + Offset(-rad, leg - d);
            out = const Offset(-1, 0);
          } else if ((d -= leg) < arc) {
            out = Offset.fromDirection(math.pi + d / rad);
            at = o + out * rad;
          } else {
            at = o + Offset(rad, d - arc);
            out = const Offset(1, 0);
          }
          final now = i == n - 1;
          final len = r * 0.42 * levels[i] * grow(n == 1 ? 0 : i / (n - 1)) * (1 + 0.05 * math.sin(t / 1.4 + i * 0.4));
          line
            ..color = now ? Colors.white : AtriumColors.dark.green.withValues(alpha: 0.35 + 0.6 * i / n)
            ..strokeWidth = (now ? 4 : 2.2) * w;
          canvas.drawLine(at, at + out * len, line);
        }
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.light != light || old.still != still || !listEquals(old.levels, levels);
}

/// A page's cover: the reading, drawn as light on flat graphite. It falls behind as the page scrolls.
class LightCover extends StatelessWidget {
  const LightCover({this.light, this.levels = const [], super.key});
  final Light? light;
  final List<double> levels;

  @override
  Widget build(BuildContext context) {
    final pos = Scrollable.maybeOf(context)?.position;
    final top = MediaQuery.paddingOf(context).top;
    return ClipRect(
      child: ColoredBox(
        color: AtriumColors.graphite,
        child: light == null
            ? null
            : AnimatedBuilder(
                animation: pos ?? const AlwaysStoppedAnimation(0),
                builder: (_, child) =>
                    Transform.translate(offset: Offset(0, pos != null && pos.hasPixels ? (pos.pixels * 0.3).clamp(-40, 130).toDouble() : 0), child: child),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(28, top + 26, 28, 132),
                  child: LightFigure(light!, levels, delay: const Duration(milliseconds: 250)),
                ),
              ),
      ),
    );
  }
}
