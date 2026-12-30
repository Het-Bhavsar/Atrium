// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/core/config.dart';
import 'package:atrium/core/routes/app_router.dart';
import 'package:atrium/core/theme/app_theme.dart';
import 'package:atrium/core/widgets/day_arch.dart';
import 'package:atrium/core/widgets/doorway.dart';
import 'package:atrium/core/widgets/light.dart';
import 'package:atrium/core/widgets/scaffolds.dart';
import 'package:atrium/features/insights/data/sample_data.dart';
import 'package:atrium/features/insights/domain/pod_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every light has levels between 0 and 1 for the demo, and draws from an empty log', () {
    final empty = PodMetrics(const [], podOnRight: false, now: DateTime(2026, 11, 8, 9));
    for (final l in Light.values) {
      final v = lightLevels(l, SampleData.instance);
      expect(v, isNotEmpty, reason: l.name);
      if (l != Light.heart && l != Light.temperature) expect(v.every((x) => x >= 0 && x <= 1.001), isTrue, reason: l.name);
      expect(lightLevels(l, empty).every((x) => x.isFinite), isTrue, reason: l.name);
    }
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final previous = FlutterError.onError;
    FlutterError.onError = (e) {
      if (!e.toString().contains('overflowed')) previous?.call(e); // the test font is wider than SF
    };
    addTearDown(() => FlutterError.onError = previous);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: buildTheme(Brightness.light),
          routerConfig: buildRouter(),
        ),
      ),
    );
    await run(tester, 2000);
  }

  testWidgets('dragging the light reads that minute, and letting go comes back to now', (tester) async {
    await open(tester);
    expect(find.text('Recovery'), findsWidgets);
    final box = tester.getRect(find.byType(DayArch));
    final g = await tester.startGesture(Offset(box.center.dx - 122, box.top + DayArch.height * 0.6)); // the left leg, asleep
    await tester.pump(const Duration(milliseconds: 50));
    await g.moveBy(const Offset(0, -20));
    await run(tester, 400);
    expect(find.textContaining('asleep'), findsWidgets);
    await g.up();
    await run(tester, 4000);
    expect(find.textContaining('Drag the light'), findsOneWidget);
  }, skip: kRealData); // reads the demo's night

  testWidgets('a doorway opens its page and the page closes back to Today', (tester) async {
    await open(tester);
    final door = find.byKey(const ValueKey(Light.sleep));
    await tester.scrollUntilVisible(door, 200, scrollable: find.byType(Scrollable).first);
    await run(tester, 300);
    await tester.tapAt(tester.getTopLeft(door) + const Offset(80, 60));
    await run(tester, 1200);
    expect(find.text('Time asleep'), findsWidgets);
    await tester.tap(find.byType(RoundClose));
    await run(tester, 1200);
    expect(find.byType(Doorway), findsWidgets);
    expect(find.text('Time asleep'), findsNothing);
  });
}

Future<void> run(WidgetTester tester, int ms) async {
  for (var i = 0; i < ms; i += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
