// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:math' as math;

import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/features/insights/domain/metrics.dart';
import 'package:atrium/features/insights/domain/metrics_source.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// What the person was doing in a stretch of today, in minutes after midnight.
typedef DaySpan = ({int from, int to, String name, bool asleep});

/// Today as an arch of light: midnight at the left foot, noon at the top, midnight at the right foot. A ray stands for
/// every ten minutes, as long as the pulse was fast. Drag the light along it and the reading follows.
class DayArch extends StatefulWidget {
  const DayArch({
    required this.hr,
    required this.spans,
    required this.restingBpm,
    required this.header,
    required this.value,
    required this.label,
    required this.hint,
    required this.onHome,
    this.seek,
    this.fallbackMinute = 0,
    super.key,
  });

  /// The last day's pulse; only today's part (minute 0 on) is drawn.
  final List<HrSample> hr;
  final List<DaySpan> spans;
  final double restingBpm;
  final Widget header;

  /// The reading in the arch while the light rests at its latest minute.
  final String value;
  final String label;
  final String hint;
  final VoidCallback onHome;

  /// Moves the light to a minute of today, from somewhere else on the page.
  final ValueNotifier<int?>? seek;

  /// Where the light rests when today has no pulse yet.
  final int fallbackMinute;

  /// Of the graphite, with the 28 the white sheet laps over it.
  static const double height = 436;

  @override
  State<DayArch> createState() => _DayArchState();
}

class _DayArchState extends State<DayArch> with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  static const int _rays = 144;

  final _Repaint _frame = _Repaint();
  final ValueNotifier<({String value, String label, String hint, bool home})?> _read = ValueNotifier(null);
  Ticker? _ticker;
  Duration _last = Duration.zero;
  Timer? _back;
  ScrollPosition? _scroll;

  late List<double?> _bpm;
  late int _now;
  double _pos = 0;
  double _vel = 0;
  double _target = 0;
  double _intro = 0;
  double _clock = 0;
  bool _drag = false;
  bool _home = true;
  String _state = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
    _target = _now.toDouble();
    widget.seek?.addListener(_onSeek);
  }

  void _load() {
    final sums = List.filled(_rays, 0.0);
    final counts = List.filled(_rays, 0);
    var last = -1;
    for (final s in widget.hr) {
      if (s.minute < 0 || s.minute >= 1440 || s.bpm <= 0) continue;
      sums[s.minute ~/ 10] += s.bpm;
      counts[s.minute ~/ 10]++;
      last = math.max(last, s.minute);
    }
    _bpm = [for (var i = 0; i < _rays; i++) counts[i] == 0 ? null : sums[i] / counts[i]];
    _now = last < 0 ? widget.fallbackMinute : last;
  }

  @override
  void didUpdateWidget(DayArch old) {
    super.didUpdateWidget(old);
    if (old.seek != widget.seek) {
      old.seek?.removeListener(_onSeek);
      widget.seek?.addListener(_onSeek);
    }
    if (old.hr != widget.hr || old.fallbackMinute != widget.fallbackMinute) {
      _load();
      if (_home) _target = _now.toDouble();
    }
    if (_ticker == null) _settle();
    _readout();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scroll = Scrollable.maybeOf(context)?.position;
    if (Motion.reduced(context)) {
      _ticker?.dispose();
      _ticker = null;
      _settle();
    } else if (_ticker == null) {
      _ticker = createTicker(_tick);
      unawaited(_ticker!.start().orCancel.catchError((_) {}));
    }
    _readout();
  }

  @override
  void dispose() {
    widget.seek?.removeListener(_onSeek);
    _back?.cancel();
    _ticker?.dispose();
    _frame.dispose();
    _read.dispose();
    super.dispose();
  }

  void _onSeek() {
    final m = widget.seek?.value;
    if (m == null) return;
    _home = false;
    _intro = 1;
    _target = m.clamp(0, _now).toDouble();
    if (_ticker == null) _settle();
    _goHome(const Duration(milliseconds: 4200));
  }

  /// Without motion: the light is where it should be.
  void _settle() {
    _intro = 1;
    _pos = _target;
    _publish();
  }

  void _tick(Duration e) {
    final dt = math.min(0.033, (e - _last).inMicroseconds / 1e6);
    _last = e;
    if (_scroll != null && _scroll!.hasPixels && _scroll!.pixels > DayArch.height) return; // out of sight
    _clock += dt;
    if (_intro < 1) _intro = math.min(1, _clock / 2.2);
    if (_intro < 1 && !_drag) {
      _pos = _now * (1 - math.pow(1 - _intro, 3).toDouble());
    } else {
      _vel += ((_target - _pos) * (_drag ? 420 : 70) - _vel * (_drag ? 38 : 15)) * dt;
      _pos = (_pos + _vel * dt).clamp(0, _now).toDouble();
    }
    _publish();
  }

  void _publish() {
    _readout();
    _frame.ping();
  }

  String _doing(double m) {
    for (final s in widget.spans) {
      if (m >= s.from && m <= s.to) return s.name;
    }
    return 'Awake';
  }

  void _readout() {
    if (_home && !_drag && (_pos - _now).abs() < 4 || _bpm.every((b) => b == null)) {
      _state = '';
      _read.value = (value: _counted(widget.value), label: widget.label, hint: widget.hint, home: true);
      return;
    }
    if (_intro < 1) {
      _read.value = (value: _counted(widget.value), label: widget.label, hint: widget.hint, home: true);
      return;
    }
    final m = _pos.round();
    final bpm = _bpm[(m ~/ 10).clamp(0, _rays - 1)];
    final doing = _doing(_pos);
    if (_drag && _state.isNotEmpty && _state != doing) unawaited(HapticFeedback.selectionClick());
    _state = doing;
    _read.value = (value: bpm == null ? '–' : '${bpm.round()}', label: 'beats a minute', hint: '${clockLabel(m)}, ${doing.toLowerCase()}', home: false);
  }

  /// Whole numbers count up with the light.
  String _counted(String v) {
    final n = int.tryParse(v);
    return n == null || _intro >= 1 ? v : '${(n * (1 - math.pow(1 - _intro, 3))).round()}';
  }

  void _goHome(Duration after) {
    _back?.cancel();
    _back = Timer(after, () {
      _home = true;
      _target = _now.toDouble();
      widget.seek?.value = null;
      if (_ticker == null) _settle();
    });
  }

  void _seekTo(Offset p) {
    _target = _Arch.minuteAt(p).clamp(0, _now).toDouble();
    if (_ticker == null) _settle();
  }

  void _step(int by) {
    _home = false;
    _intro = 1;
    _target = (_target + by).clamp(0, _now).toDouble();
    if (_ticker == null) _settle();
    _goHome(const Duration(seconds: 6));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final width = MediaQuery.sizeOf(context).width;
    final top = MediaQuery.paddingOf(context).top;
    final m = _target.round();
    return SizedBox(
      height: DayArch.height,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned.fill(child: ColoredBox(color: AtriumColors.graphite)),
            Positioned(
              left: width / 2 - 195,
              top: 0,
              width: 390,
              height: DayArch.height,
              child: Semantics(
                slider: true,
                label: 'Your day, midnight to midnight',
                value: '${clockLabel(m)}, ${_bpm[(m ~/ 10).clamp(0, _rays - 1)]?.round() ?? 'no'} beats a minute, ${_doing(m.toDouble())}',
                increasedValue: clockLabel((m + 30).clamp(0, _now)),
                decreasedValue: clockLabel((m - 30).clamp(0, _now)),
                onIncrease: () => _step(30),
                onDecrease: () => _step(-30),
                child: Listener(
                  onPointerDown: (e) {
                    if (!_Arch.onRing(e.localPosition)) return;
                    _back?.cancel();
                    _drag = true;
                    _home = false;
                    _intro = 1;
                    _seekTo(e.localPosition);
                  },
                  onPointerMove: (e) {
                    if (_drag) _seekTo(e.localPosition);
                  },
                  onPointerUp: (_) => _drop(),
                  onPointerCancel: (_) => _drop(),
                  child: RawGestureDetector(
                    behavior: HitTestBehavior.translucent,
                    gestures: {_RingRecognizer: GestureRecognizerFactoryWithHandlers<_RingRecognizer>(_RingRecognizer.new, (_) {})},
                    child: RepaintBoundary(child: CustomPaint(painter: _ArchPainter(this))),
                  ),
                ),
              ),
            ),
            Positioned(left: 22, right: 18, top: math.max(top, 24) + 2, child: widget.header),
            Positioned(
              left: width / 2 - 88,
              width: 176,
              top: 198,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onHome,
                child: ValueListenableBuilder(
                  valueListenable: _read,
                  builder: (_, r, _) => r == null ? const SizedBox(height: 150) : _Readout(r.value, r.label, r.hint),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _drop() {
    if (!_drag) return;
    _drag = false;
    _goHome(const Duration(milliseconds: 1800));
  }
}

class _Readout extends StatelessWidget {
  const _Readout(this.value, this.label, this.hint);
  final String value;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    const white = AtriumColors.onPhoto;
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: AtriumType.serifAt(
              92,
              weight: 300,
              color: white,
              height: 0.98,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures(), FontFeature.liningFigures()]),
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AtriumType.bodyStrong(white).copyWith(fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 2),
        Text(hint, textAlign: TextAlign.center, style: AtriumType.secondary(white.withValues(alpha: 0.7))),
      ],
    );
  }
}

class _Repaint extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// Takes the touch at once when it lands on the ring, so dragging the light never scrolls the page.
class _RingRecognizer extends EagerGestureRecognizer {
  @override
  bool isPointerAllowed(PointerDownEvent event) => _Arch.onRing(event.localPosition) && super.isPointerAllowed(event);
}

/// The arch, in a box 390 wide.
abstract final class _Arch {
  static const double cx = 195;
  static const double cy = 252;
  static const double rad = 118;
  static const double leg = 96;
  static const double arc = math.pi * rad;
  static const double length = arc + 2 * leg;

  /// The point at fraction [f] of the way along, and the direction outwards.
  static (Offset, Offset) at(double f) {
    var d = f * length;
    if (d < leg) return (Offset(cx - rad, cy + leg - d), const Offset(-1, 0));
    d -= leg;
    if (d < arc) {
      final out = Offset.fromDirection(math.pi + d / rad);
      return (const Offset(cx, cy) + out * rad, out);
    }
    return (Offset(cx + rad, cy + d - arc), const Offset(1, 0));
  }

  static double minuteAt(Offset p) {
    final d = p.dy > cy ? (p.dx < cx ? leg - (p.dy - cy) : leg + arc + (p.dy - cy)) : leg + (math.atan2(p.dy - cy, p.dx - cx) + math.pi) * rad;
    return (d / length * 1440).clamp(0, 1440).toDouble();
  }

  static bool onRing(Offset p) {
    if (p.dy > cy + leg + 26) return false;
    final r = p.dy > cy ? (p.dx - cx).abs() : (p - const Offset(cx, cy)).distance;
    return r > 88 && r < 170;
  }
}

class _ArchPainter extends CustomPainter {
  _ArchPainter(this.s) : super(repaint: s._frame);
  final _DayArchState s;

  static const _lit = AtriumColors.dark;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..strokeCap = StrokeCap.round;
    final base = (s.widget.restingBpm > 0 ? s.widget.restingBpm : 54) - 8;
    for (var i = 0; i < _DayArchState._rays; i++) {
      final m = i * 10 + 5;
      final f = m / 1440;
      final (at, out) = _Arch.at(f);
      final bpm = s._bpm[i];
      if (bpm == null) {
        line
          ..color = Colors.white.withValues(alpha: 0.38)
          ..strokeWidth = 1.6;
        canvas.drawLine(at, at + out * 2, line);
        continue;
      }
      final near = math.exp(-math.pow((m - s._pos) / 34, 2));
      final grow = 1 - math.pow(1 - (s._intro * 1.5 - f * 0.5).clamp(0.0, 1.0), 3).toDouble();
      final h = ((8 + (bpm - base) * 0.36) * (1 + near * 0.5)).clamp(4, 54) * grow;
      var colour = _lit.green;
      for (final x in s.widget.spans) {
        if (m >= x.from && m <= x.to) colour = x.asleep ? _lit.ir : _lit.red;
      }
      line
        ..color = colour
        ..strokeWidth = 2.3 + near * 1.3;
      canvas.drawLine(at, at + out * h, line);
      canvas.drawCircle(at + out * h, 1.15, Paint()..color = Colors.white.withValues(alpha: 0.5 + near * 0.5));
    }
    // The light, beating at that minute's pulse.
    final (at, _) = _Arch.at(s._pos / 1440);
    final bpm = s._bpm[(s._pos ~/ 10).clamp(0, _DayArchState._rays - 1)] ?? 60;
    final beat = s._ticker == null ? 0.0 : math.pow(math.max(0, math.sin(s._clock / 60 * bpm % 1 * 2 * math.pi)), 6).toDouble();
    final r = 11 + beat * 2.6 + (s._drag ? 5 : 0);
    canvas
      ..drawCircle(
        at,
        r * 2.3,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x80FFFFFF), Color(0x33FFFFFF), Color(0x00FFFFFF)],
            stops: [0.3, 0.55, 1],
          ).createShader(Rect.fromCircle(center: at, radius: r * 2.3)),
      )
      ..drawCircle(at, r, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_ArchPainter old) => true;
}
