// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:math' as math;

import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/features/pod/domain/pod.dart';
import 'package:flutter/material.dart';

/// Where the pod goes: one fine line draws a head from the side on graphite, then the pod lights up in its place.
/// The right side faces right, the left side is its mirror image.
class FitFigure extends StatefulWidget {
  const FitFigure({required this.glasses, this.side = WearSide.right, this.alignment = Alignment.center, this.scale = 1, super.key});
  final bool glasses;
  final WearSide side;

  /// Where the 300 x 400 drawing sits when the box has another shape; it covers the box.
  final Alignment alignment;
  final double scale;

  /// The pod's centre in the 300 x 400 drawing.
  static Offset podAt({required bool glasses}) => glasses ? const Offset(163, 138) : const Offset(163, 162);

  @override
  State<FitFigure> createState() => _FitFigureState();
}

class _FitFigureState extends State<FitFigure> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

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
  void didUpdateWidget(FitFigure old) {
    super.didUpdateWidget(old);
    if ((old.side != widget.side || old.glasses != widget.glasses) && !Motion.reduced(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: widget.glasses
        ? 'Drawing: the pod upright on the ${widget.side.word} temporal region, just above the glasses arm'
        : 'Drawing: the pod upright in the ${widget.side.word} temporal hollow, behind the corner of the eye',
    child: ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: AtriumColors.graphite),
          CustomPaint(
            painter: _FitPainter(_c, glasses: widget.glasses, mirror: widget.side == WearSide.left, alignment: widget.alignment, scale: widget.scale),
          ),
        ],
      ),
    ),
  );
}

class _FitPainter extends CustomPainter {
  _FitPainter(this.t, {required this.glasses, required this.mirror, required this.alignment, required this.scale}) : super(repaint: t);
  final Animation<double> t;
  final bool glasses;
  final bool mirror;
  final Alignment alignment;
  final double scale;

  /// Points of each stroke: a start, then cubic segments.
  static const _face = [
    150.0, 30.0, 176.0, 32.0, 200.0, 48.0, 211.0, 74.0, 219.0, 93.0, 221.0, 110.0, 222.0, 124.0, 223.0, 133.0, 221.0, 139.0, 220.0, 146.0, //
    219.0, 153.0, 223.0, 160.0, 229.0, 171.0, 235.0, 182.0, 243.0, 193.0, 248.0, 203.0, 251.0, 210.0, 247.0, 215.0, 239.0, 217.0, //
    234.0, 218.0, 231.0, 220.0, 231.0, 224.0, 231.0, 229.0, 236.0, 232.0, 237.0, 237.0, 238.0, 241.0, 234.0, 243.0, 230.0, 244.0, //
    234.0, 246.0, 236.0, 249.0, 235.0, 253.0, 234.0, 259.0, 228.0, 260.0, 227.0, 265.0, 226.0, 270.0, 231.0, 275.0, 232.0, 283.0, //
    233.0, 295.0, 225.0, 305.0, 212.0, 308.0, 200.0, 311.0, 187.0, 311.0, 176.0, 312.0, 166.0, 313.0, 161.0, 320.0, 160.0, 332.0, //
    159.0, 354.0, 164.0, 378.0, 176.0, 420.0,
  ];
  static const _back = [
    150.0, 30.0, 104.0, 24.0, 58.0, 50.0, 44.0, 98.0, 34.0, 134.0, 41.0, 172.0, 55.0, 204.0, 66.0, 230.0, 70.0, 256.0, 66.0, 286.0, //
    62.0, 322.0, 50.0, 362.0, 32.0, 420.0,
  ];
  static const _jaw = [176.0, 312.0, 150.0, 304.0, 130.0, 284.0, 122.0, 256.0];
  static const _ear = [
    126.0, 172.0, 116.0, 158.0, 98.0, 162.0, 97.0, 182.0, 96.0, 202.0, 106.0, 210.0, 109.0, 224.0, 112.0, 238.0, 126.0, 240.0, 128.0, 226.0, //
    129.0, 218.0, 125.0, 212.0, 128.0, 204.0,
  ];
  static const _earIn = [120.0, 178.0, 113.0, 174.0, 106.0, 180.0, 108.0, 190.0, 110.0, 198.0, 117.0, 198.0, 117.0, 206.0];
  static const _lid = [191.0, 163.0, 197.0, 168.0, 206.0, 168.0, 212.0, 164.0];
  static const _lens = [
    223.0, 151.0, 212.0, 147.0, 198.0, 147.0, 189.0, 151.0, 186.0, 165.0, 191.0, 183.0, 204.0, 185.0, 217.0, 186.0, 224.0, 174.0, 226.0, 166.0, //
  ];
  static const _arm = [189.0, 153.0, 168.0, 158.0, 146.0, 162.0, 122.0, 166.0, 112.0, 168.0, 104.0, 174.0, 101.0, 186.0];

  static Path _path(List<double> p) {
    final path = Path()..moveTo(p[0], p[1]);
    for (var i = 2; i + 5 < p.length; i += 6) {
      path.cubicTo(p[i], p[i + 1], p[i + 2], p[i + 3], p[i + 4], p[i + 5]);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size s) {
    final k = math.max(s.width / 300, s.height / 400) * scale;
    canvas
      ..save()
      ..translate((s.width - 300 * k) * (alignment.x + 1) / 2, (s.height - 400 * k) * (alignment.y + 1) / 2)
      ..scale(k);
    if (mirror) {
      canvas
        ..translate(300, 0)
        ..scale(-1, 1);
    }
    double part(double from, double to) => Curves.easeInOutCubic.transform(((t.value - from) / (to - from)).clamp(0.0, 1.0));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.5 / k * math.max(1, s.shortestSide / 260)
      ..color = AtriumColors.onPhoto;
    void draw(List<double> p, double f, [double opacity = 1]) {
      if (f <= 0) return;
      final path = _path(p);
      line.color = AtriumColors.onPhoto.withValues(alpha: opacity);
      if (f >= 1) {
        canvas.drawPath(path, line);
        return;
      }
      for (final m in path.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * f), line);
      }
    }

    draw(_face, part(0, 0.62));
    draw(_back, part(0, 0.62));
    draw(_jaw, part(0.4, 0.68), 0.7);
    draw(_ear, part(0.3, 0.66));
    draw(_earIn, part(0.45, 0.7), 0.7);
    draw(_lid, part(0.5, 0.7));
    if (glasses) {
      draw(_lens, part(0.5, 0.78));
      draw(_arm, part(0.6, 0.84));
    }

    // The pod, 11 x 20.9 mm at the head's scale, arriving with its light.
    final on = part(0.78, 1);
    if (on > 0) {
      final c = FitFigure.podAt(glasses: glasses);
      final halo = Rect.fromCircle(center: c, radius: 34);
      canvas
        ..drawCircle(
          c,
          34,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFF7DF5B4).withValues(alpha: 0.75 * on),
                const Color(0x007DF5B4),
              ],
            ).createShader(halo),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 12 * on, height: 23 * on), const Radius.circular(6)),
          Paint()..color = Colors.white,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FitPainter old) => old.glasses != glasses || old.mirror != mirror || old.alignment != alignment || old.scale != scale;
}
