// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:ui' show lerpDouble;

import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/light.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

RRect _door(Rect r) {
  final top = Radius.circular(r.width / 2);
  const foot = Radius.circular(Radii.card);
  return RRect.fromRectAndCorners(r, topLeft: top, topRight: top, bottomLeft: foot, bottomRight: foot);
}

/// An arched doorway onto a reading. [onOpen] gets where it stands, so its page can open out of it.
class Doorway extends StatefulWidget {
  const Doorway({required this.light, required this.levels, required this.value, required this.name, required this.onOpen, this.unit = '', super.key});
  final Light light;
  final List<double> levels;
  final String value;
  final String unit;
  final String name;
  final ValueChanged<Rect> onOpen;

  @override
  State<Doorway> createState() => _DoorwayState();
}

class _DoorwayState extends State<Doorway> {
  bool _down = false;

  Rect? get _rect {
    final box = context.findRenderObject();
    return box is RenderBox && box.hasSize && box.attached ? box.localToGlobal(Offset.zero) & box.size : null;
  }

  void _open() {
    HapticFeedback.lightImpact();
    final r = _rect;
    if (r != null) widget.onOpen(r);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${widget.name}, ${widget.value} ${widget.unit}'.trim(),
      excludeSemantics: true,
      onTap: _open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: _open,
        child: AnimatedScale(
          scale: _down ? 0.955 : 1,
          duration: Motion.of(context, const Duration(milliseconds: 420)),
          curve: _down ? Motion.ease : Motion.spring,
          child: SizedBox(
            height: 246,
            child: ClipPath(
              clipper: const _DoorClipper(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: AtriumColors.graphite),
                  Positioned(left: 12, right: 12, top: 28, height: 146, child: LightFigure(widget.light, widget.levels)),
                  Positioned(
                    left: 16,
                    right: 10,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: widget.value,
                                style: AtriumType.serifAt(42, weight: 300, color: Colors.white, height: 1),
                              ),
                              if (widget.unit.isNotEmpty) TextSpan(text: ' ${widget.unit}', style: AtriumType.unit(Colors.white.withValues(alpha: 0.85))),
                            ],
                          ),
                          maxLines: 1,
                        ),
                        const SizedBox(height: 2),
                        Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AtriumType.bodyStrong(Colors.white).copyWith(fontSize: 15)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DoorClipper extends CustomClipper<Path> {
  const _DoorClipper();
  @override
  Path getClip(Size size) => Path()..addRRect(_door(Offset.zero & size));
  @override
  bool shouldReclip(_DoorClipper old) => false;
}

/// A page that opens out of the doorway at [from] and closes back into it. A swipe from the left edge closes it too.
class DoorPage extends CustomTransitionPage<void> {
  DoorPage({required Rect from, required super.child, super.key})
    : super(
        transitionDuration: const Duration(milliseconds: 680),
        reverseTransitionDuration: const Duration(milliseconds: 460),
        transitionsBuilder: (context, a, _, child) => ClipPath(
          clipper: _OpeningClipper(CurvedAnimation(parent: a, curve: Motion.ease, reverseCurve: const Cubic(0.6, 0, 0.8, 0.3)), from),
          child: _EdgeSwipe(child: child),
        ),
      );
}

class _OpeningClipper extends CustomClipper<Path> {
  _OpeningClipper(this.t, this.from) : super(reclip: t);
  final Animation<double> t;
  final Rect from;

  @override
  Path getClip(Size size) {
    final v = t.value;
    final full = Offset.zero & size;
    if (v >= 1) return Path()..addRect(full);
    final r = Rect.lerp(from, full, v)!;
    final top = Radius.circular(lerpDouble(from.width / 2, 0, v)!);
    final foot = Radius.circular(lerpDouble(Radii.card, 0, v)!);
    return Path()..addRRect(RRect.fromRectAndCorners(r, topLeft: top, topRight: top, bottomLeft: foot, bottomRight: foot));
  }

  @override
  bool shouldReclip(_OpeningClipper old) => old.from != from || old.t != t;
}

class _EdgeSwipe extends StatelessWidget {
  const _EdgeSwipe({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      Positioned(
        left: 0,
        top: 0,
        bottom: 0,
        width: 20,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onHorizontalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) > 250 && context.canPop()) context.pop();
          },
        ),
      ),
    ],
  );
}
