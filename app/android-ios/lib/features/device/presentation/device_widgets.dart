// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:math' as math;

import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Product cutout on a soft card (the prototype's `.cut-card`), with an optional caption.
class CutCard extends StatelessWidget {
  const CutCard({
    required this.image,
    required this.semanticLabel,
    this.caption,
    this.dim = false,
    this.maxImageHeight = 200,
    this.widthFactor = 0.7,
    super.key,
  });
  final String image;
  final String semanticLabel;
  final Widget? caption;

  /// Greyscale and faded, for a pod that isn't connected.
  final bool dim;
  final double maxImageHeight;
  final double widthFactor;

  static const List<double> _greyscale = [0.2126, 0.7152, 0.0722, 0, 0, 0.2126, 0.7152, 0.0722, 0, 0, 0.2126, 0.7152, 0.0722, 0, 0, 0, 0, 0, 1, 0];

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    Widget img = Image.asset('assets/img/$image.png', fit: BoxFit.contain, semanticLabel: semanticLabel);
    if (dim) {
      img = Opacity(
        opacity: 0.45,
        child: ColorFiltered(colorFilter: const ColorFilter.matrix(_greyscale), child: img),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(Space.l, 18, Space.l, Space.l),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: t.hair, width: 0.5),
        color: t.card,
      ),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, c) => ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widthFactor >= 1 ? c.maxWidth : math.min(c.maxWidth * widthFactor, 260), maxHeight: maxImageHeight),
              child: img,
            ),
          ),
          if (caption != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox(width: double.infinity, child: caption),
            ),
        ],
      ),
    );
  }
}

/// The pod floating over the page: it turns slowly by itself and follows a finger.
class PodStage extends StatefulWidget {
  const PodStage({
    required this.image,
    required this.semanticLabel,
    this.caption,
    this.dim = false,
    this.shadow = true,
    this.height = 300,
    this.width = 280,
    super.key,
  });
  final String image;
  final String semanticLabel;
  final Widget? caption;

  /// Grey and still, for a pod that isn't connected.
  final bool dim;

  /// Off where there is no ground under it.
  final bool shadow;
  final double height;
  final double width;

  @override
  State<PodStage> createState() => _PodStageState();
}

class _PodStageState extends State<PodStage> with SingleTickerProviderStateMixin {
  final ValueNotifier<({double x, double y, double lift})> _pose = ValueNotifier((x: 0, y: 0, lift: 0));
  Ticker? _ticker;
  Offset? _held;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context) || widget.dim) {
      _ticker?.dispose();
      _ticker = null;
    } else if (_ticker == null) {
      _ticker = createTicker(_tick);
      _ticker!.start();
    }
  }

  void _tick(Duration e) {
    final s = e.inMicroseconds / 1e6;
    final h = _held;
    final tx = h == null ? math.sin(s / 2.3) * 0.16 : (h.dx * 0.006).clamp(-0.8, 0.8);
    final ty = h == null ? math.cos(s / 3.1) * 0.09 : (-h.dy * 0.005).clamp(-0.6, 0.6);
    final p = _pose.value;
    _pose.value = (x: p.x + (tx - p.x) * 0.09, y: p.y + (ty - p.y) * 0.09, lift: math.sin(s / 1.7) * 5);
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _pose.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget img = Image.asset('assets/img/${widget.image}.png', width: widget.width, fit: BoxFit.contain, semanticLabel: widget.semanticLabel);
    if (widget.dim) {
      img = Opacity(
        opacity: 0.45,
        child: ColorFiltered(colorFilter: const ColorFilter.matrix(CutCard._greyscale), child: img),
      );
    }
    return Column(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => _held = Offset.zero,
          onHorizontalDragUpdate: (d) => _held = (_held ?? Offset.zero) + d.delta,
          onHorizontalDragEnd: (_) => _held = null,
          onHorizontalDragCancel: () => _held = null,
          child: SizedBox(
            height: widget.height,
            width: double.infinity,
            child: ValueListenableBuilder(
              valueListenable: _pose,
              child: img,
              builder: (context, p, child) => Stack(
                alignment: Alignment.center,
                children: [
                  // Its shadow on the page: smaller and softer as it rises.
                  if (widget.shadow)
                    Positioned(
                      bottom: 22,
                      child: Container(
                        width: widget.width * (0.62 - p.lift * 0.006),
                        height: 16,
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.all(Radius.elliptical(120, 10)),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2 - p.lift * 0.006), blurRadius: 26, spreadRadius: -2)],
                        ),
                      ),
                    ),
                  Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0011)
                      ..translateByDouble(0, -p.lift, 0, 1)
                      ..rotateY(p.x)
                      ..rotateX(p.y),
                    child: child,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (widget.caption != null) Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, Space.xxl), child: widget.caption),
      ],
    );
  }
}

/// Full-width grey pill (the prototype's `.btn.grey`).
class GreyButton extends StatelessWidget {
  const GreyButton(this.label, {required this.onPressed, super.key});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return Pressable(
      onTap: onPressed,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: BorderRadius.circular(Radii.pill),
          border: Border.all(color: t.hair, width: 0.5),
        ),
        child: Text(label, style: AtriumType.button(t.ink)),
      ),
    );
  }
}

/// Full-width red pill for destructive confirmations.
class DangerButton extends StatelessWidget {
  const DangerButton(this.label, {required this.onPressed, super.key});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return Pressable(
      onTap: onPressed,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: t.red, borderRadius: BorderRadius.circular(Radii.pill)),
        child: Text(label, style: AtriumType.button(t.buttonInk)),
      ),
    );
  }
}

/// Small muted note under a list (the prototype's `.list-f`).
class ListFoot extends StatelessWidget {
  const ListFoot(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 11, 4, 0),
    child: Text(text, style: AtriumType.secondary(AtriumColors.of(context).ink2).copyWith(fontSize: 13.5, height: 1.45)),
  );
}

/// Brief confirmation from Atrium (the prototype's banner toast).
void showAtriumToast(BuildContext context, String text) {
  final t = AtriumColors.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: t.cardSolid,
        elevation: 6,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.small)),
        duration: const Duration(milliseconds: 5200),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Atrium', style: AtriumType.secondary(t.ink).copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(text, style: AtriumType.secondary(t.ink2)),
          ],
        ),
      ),
    );
}
