// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:math' as math;
import 'dart:ui';

import 'package:atrium/core/theme/app_theme.dart';
import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/core/widgets/light.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

/// Detail page: the reading drawn as light on graphite, then a sheet with one serif sentence and
/// the charts (Recovery, Heart, Sleep, Effort, Skin temperature, Why Atrium).
class CoverPage extends StatefulWidget {
  const CoverPage({
    required this.title,
    required this.subtitle,
    required this.reading,
    required this.story,
    required this.children,
    this.light,
    this.levels = const [],
    super.key,
  });

  final Light? light;
  final List<double> levels;
  final String title;
  final String subtitle;

  /// Number or mark on the cover, right side.
  final Widget reading;
  final String story;
  final List<Widget> children;

  @override
  State<CoverPage> createState() => _CoverPageState();
}

class _CoverPageState extends State<CoverPage> {
  static const double _cover = 456;
  bool _pastCover = false;

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final past = n.metrics.pixels > _cover - 28 - MediaQuery.paddingOf(context).top;
    if (past != _pastCover) setState(() => _pastCover = past);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final t = AtriumColors.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light status icons on the cover; the theme's once the sheet reaches the top.
      value: !_pastCover || dark ? kLightBars : kDarkBars,
      child: Scaffold(
        backgroundColor: t.bg,
        body: Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  SizedBox(
                    height: _cover,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        LightCover(light: w.light, levels: w.levels),
                        Positioned(
                          left: 20,
                          right: 20,
                          bottom: 46,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(w.title, style: AtriumType.serifAt(w.title.length > 9 ? 32 : 40, color: Colors.white, height: 1)),
                                    const SizedBox(height: 8),
                                    Text(w.subtitle, style: AtriumType.secondary(Colors.white.withValues(alpha: 0.86)).copyWith(fontSize: 15)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: Space.m),
                              w.reading,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(0, -28),
                    child: Container(
                      decoration: BoxDecoration(
                        color: t.bg,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                      ),
                      padding: EdgeInsets.fromLTRB(Space.gutter, 28, Space.gutter, MediaQuery.paddingOf(context).bottom + 110),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Reveal(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(4, 0, 4, 22),
                              child: Text(w.story, style: AtriumType.serifAt(27, color: t.ink, height: 1.22)),
                            ),
                          ),
                          for (var i = 0; i < w.children.length; i++) Reveal(order: i + 1, child: w.children[i]),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_pastCover) StatusBarFrost(height: top),
            Positioned(right: 14, top: top + 6, child: const RoundClose()),
          ],
        ),
      ),
    );
  }
}

/// Closes a page that opened out of a doorway.
class RoundClose extends StatelessWidget {
  const RoundClose({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Close',
    child: Pressable(
      onTap: () => context.canPop() ? context.pop() : context.go('/today'),
      child: Container(
        width: 44,
        height: 44,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2B2B2F)),
        alignment: Alignment.center,
        child: CustomPaint(size: const Size.square(13), painter: _CrossPainter()),
      ),
    ),
  );
}

class _CrossPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(Offset.zero, s.bottomRight(Offset.zero), p)
      ..drawLine(s.topRight(Offset.zero), s.bottomLeft(Offset.zero), p);
  }

  @override
  bool shouldRepaint(_CrossPainter old) => false;
}

/// White cover reading: a big number with its unit.
class CoverNumber extends StatelessWidget {
  const CoverNumber(this.value, this.unit, {super.key});
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    // Whole numbers count up as the page opens, like the gauges; anything else (e.g. "+0.2") just shows.
    final n = int.tryParse(value);
    if (n == null || Motion.reduced(context)) return _text(value);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: n.toDouble()),
      duration: Motion.gauge,
      curve: Motion.ease,
      builder: (_, v, _) => _text('${v.round()}'),
    );
  }

  Widget _text(String value) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: value,
          style: AtriumType.serifAt(
            value.length > 3 ? 68 : 96,
            weight: 300,
            color: Colors.white,
            height: 0.84,
          ).copyWith(fontFeatures: const [FontFeature.liningFigures()]),
        ),
        if (unit.isNotEmpty)
          TextSpan(
            text: ' $unit',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Colors.white.withValues(alpha: 0.85)),
          ),
      ],
    ),
  );
}

/// Plain page with a large serif title (Trends, Device, Settings, Skin pad, Pod software).
class PlainPage extends StatelessWidget {
  const PlainPage({required this.title, required this.children, this.back, this.eyebrow, this.trailing, super.key});
  final String title;
  final List<Widget> children;

  /// Right of the title.
  final Widget? trailing;

  /// Back label; null on tab roots.
  final String? back;
  final String? eyebrow;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(Space.gutter, top + (back != null ? 8 : 24), Space.gutter, MediaQuery.paddingOf(context).bottom + 110),
            children: [
              if (back != null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Transform.translate(
                    offset: const Offset(-8, 0),
                    child: BackPill(label: back!),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              LargeTitle(title, eyebrow: eyebrow, trailing: trailing),
              for (var i = 0; i < children.length; i++) Reveal(order: i, child: children[i]),
            ],
          ),
          StatusBarFrost(height: top),
        ],
      ),
    );
  }
}

/// Frosted strip under the status bar so scrolled content never runs into the clock (prototype sticky navbar).
class StatusBarFrost extends StatelessWidget {
  const StatusBarFrost({required this.height, super.key});
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: height,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: ColoredBox(color: t.bg.withValues(alpha: 0.78)),
        ),
      ),
    );
  }
}

/// A page with a graphite top: light status icons over it; once [topHeight] has scrolled past,
/// the theme's icons over a [StatusBarFrost].
class GraphiteScroll extends StatefulWidget {
  const GraphiteScroll({required this.topHeight, required this.child, super.key});
  final double topHeight;
  final Widget child;

  @override
  State<GraphiteScroll> createState() => _GraphiteScrollState();
}

class _GraphiteScrollState extends State<GraphiteScroll> {
  bool _past = false;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: !_past || dark ? kLightBars : kDarkBars,
      child: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: (n) {
              final past = n.metrics.axis == Axis.vertical && n.metrics.pixels > widget.topHeight - top;
              if (past != _past) setState(() => _past = past);
              return false;
            },
            child: widget.child,
          ),
          if (_past) StatusBarFrost(height: top),
        ],
      ),
    );
  }
}

/// An [IndexedStack] whose newly chosen child fades and settles in; the others keep their state.
class FadeIndexedStack extends StatefulWidget {
  const FadeIndexedStack({required this.index, required this.children, super.key});
  final int index;
  final List<Widget> children;

  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.fade, value: 1);
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: Motion.ease);

  @override
  void didUpdateWidget(FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !Motion.reduced(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _t,
    child: AnimatedBuilder(
      animation: _t,
      builder: (_, child) => Transform.translate(offset: Offset(0, 6 * (1 - _t.value)), child: child),
      child: IndexedStack(
        index: widget.index,
        children: [
          // Nothing moves on a tab that isn't showing.
          for (final (i, c) in widget.children.indexed) TickerMode(enabled: i == widget.index, child: c),
        ],
      ),
    ),
  );
}

/// The tab roots with the dock floating over them.
class TabShell extends StatelessWidget {
  const TabShell({required this.shell, super.key});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    body: shell,
    bottomNavigationBar: Dock(
      labels: const ['Today', 'Trends', 'Agents', 'Pod'],
      index: shell.currentIndex,
      onChanged: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
    ),
  );
}

/// A dark floating bar; a light pill slides to the chosen tab.
class Dock extends StatelessWidget {
  const Dock({required this.labels, required this.index, required this.onChanged, super.key});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final n = labels.length;
    final d = Motion.of(context, const Duration(milliseconds: 520));
    return Padding(
      padding: EdgeInsets.only(bottom: math.max(MediaQuery.paddingOf(context).bottom - 8, 14)),
      child: Align(
        heightFactor: 1,
        child: Container(
          width: math.min(MediaQuery.sizeOf(context).width - 32, 82.0 * n + 10),
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.pill),
            boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 30, spreadRadius: -10, offset: Offset(0, 14))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.pill),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: dark ? const Color(0xF02B2B2F) : const Color(0xF5111113),
                  borderRadius: BorderRadius.circular(Radii.pill),
                  border: Border.all(color: const Color(0x24FFFFFF), width: 0.5),
                ),
                child: Stack(
                  children: [
                    AnimatedAlign(
                      duration: d,
                      curve: Motion.spring,
                      alignment: Alignment(-1 + 2 * index / (n - 1), 0),
                      child: FractionallySizedBox(
                        widthFactor: 1 / n,
                        heightFactor: 1,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.all(Radius.circular(Radii.pill))),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final (i, label) in labels.indexed)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: i == index,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  if (i != index) HapticFeedback.selectionClick();
                                  onChanged(i);
                                },
                                child: Center(
                                  child: AnimatedDefaultTextStyle(
                                    duration: Motion.of(context, Motion.fade),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0,
                                      color: i == index ? const Color(0xFF111113) : const Color(0xC2FFFFFF),
                                    ),
                                    child: Text(label, maxLines: 1),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
