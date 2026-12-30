// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/core/config.dart';
import 'package:atrium/core/routes/app_router.dart';
import 'package:atrium/core/theme/app_theme.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/workout/data/workout_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ProviderContainer> open(WidgetTester tester, String path, {Brightness theme = Brightness.light}) async {
  tester.view.physicalSize = const Size(1206, 2622);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // The arch and the pod never rest; with reduced motion they hold still, so pumpAndSettle can settle.
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  final previous = FlutterError.onError;
  FlutterError.onError = (e) {
    if (!e.toString().contains('overflowed')) previous?.call(e); // the test font is wider than SF
  };
  addTearDown(() => FlutterError.onError = previous);
  final c = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => DateTime(2026, 12, 29, 14, 20))]);
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(
        theme: buildTheme(theme),
        routerConfig: buildRouter(initial: path),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return c;
}

Future<void> tell(WidgetTester tester, String words) async {
  await tester.tap(find.bySemanticsLabel(RegExp('Log something')).first);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).last, words);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('say it, see what it becomes, save it, find it on the line', (tester) async {
    final c = await open(tester, '/today/day');
    await tell(tester, 'took 2 magnesium at 1');
    expect(find.text('Medicine \u00b7 Today at 13:00'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(c.read(dayLogProvider).entries.any((e) => e.text == 'Took 2 magnesium'), isTrue);
    expect(find.text('Took 2 magnesium'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a reminder shows when it will come before it is saved', (tester) async {
    final c = await open(tester, '/today/day');
    await tell(tester, 'remind me to stretch at 5');
    expect(find.text('Reminder \u00b7 Today at 17:00'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(c.read(dayLogProvider).reminders.last.text, 'Stretch');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('look back finds and jumps to the day', (tester) async {
    await open(tester, '/today/day');
    await tester.scrollUntilVisible(find.byType(TextField), 300, scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.byType(TextField), 'magnesium');
    await tester.pumpAndSettle();
    expect(find.textContaining('1 time, last on 28 December'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  }, skip: kRealData); // looks for the demo's history

  testWidgets('a workout runs, ends and can be closed', (tester) async {
    final c = await open(tester, '/today/workout');
    expect(find.text('VO\u2082 max'), findsOneWidget);
    await tester.tap(find.text('Ride'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(c.read(workoutProvider)!.sport, 'Ride');
    expect(find.text('End'), findsOneWidget);
    await tester.tap(find.text('End'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Stand still for a minute'), findsOneWidget);
    expect(c.read(dayLogProvider).workouts.last.sport, 'Ride');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(c.read(workoutProvider), isNull);
    await tester.pump(const Duration(seconds: 2));
  });

  for (final theme in Brightness.values) {
    testWidgets('Today carries the day, ${theme.name}', (tester) async {
      await open(tester, '/today', theme: theme);
      await tester.scrollUntilVisible(find.text('Your day'), 300, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.text('Start a workout'), findsOneWidget);
    });
  }
}
