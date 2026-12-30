// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:typed_data';

import 'package:atrium/features/day/data/reminder_scheduler.dart';
import 'package:atrium/features/day/data/speech_input.dart';
import 'package:atrium/features/pod/data/pod_session.dart';
import 'package:atrium/features/pod/data/pod_taps.dart';
import 'package:atrium/features/pod/domain/pod.dart';
import 'package:atrium/features/workout/data/workout_provider.dart';
import 'package:atrium/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeSpeech implements SpeechInput {
  FakeSpeech([this.refuse]);
  final String? refuse;
  // ignore: close_sinks, lives as long as the test
  final said = StreamController<(String, bool)>.broadcast();
  int listens = 0;
  @override
  Future<String?> listen() async {
    listens++;
    return refuse;
  }

  @override
  Future<void> stop() async {}
  @override
  Stream<(String, bool)> get words => said.stream;
  @override
  Future<String?> recognizeFile(String path) async => null;
}

class FakePhone implements ReminderScheduler {
  final shown = <String>[];
  // ignore: close_sinks, lives as long as the test
  final taps = StreamController<String>.broadcast();
  @override
  Future<bool> allow() async => true;
  @override
  Future<void> replaceAll(List<Due> dues) async {}
  @override
  Future<void> showNow({required String title, required String body, required String payload}) async => shown.add(payload);
  @override
  Stream<String> get opened => taps.stream;
}

void main() {
  test('Tap 0x0402', () {
    final t = PodTap.parse(Uint8List.fromList([2, 1, 3, 0, 0x78, 0x56, 0x34, 0x12]))!;
    expect((t.sequence, t.count, t.time), (0x0102, 3, 0x12345678));
    expect(PodTap.parse(Uint8List.fromList([1, 0, 0, 0, 0, 0, 0, 0])), isNull, reason: 'read before any tap');
    expect(PodTap.parse(Uint8List(4)), isNull);
  });

  test('a workout lifts Lite to Smart and nothing else', () {
    expect(PodSession.modeFor(MeasureMode.lite, workout: true), MeasureMode.smart);
    expect(PodSession.modeFor(MeasureMode.lite, workout: false), MeasureMode.lite);
    expect(PodSession.modeFor(MeasureMode.full, workout: true), MeasureMode.full);
  });

  late FakePhone phone;
  late ProviderContainer c;

  Future<void> open(WidgetTester tester, FakeSpeech speech, {String start = '/today'}) async {
    tester.view.physicalSize = const Size(1206, 2622);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final previous = FlutterError.onError;
    FlutterError.onError = (e) {
      if (!e.exceptionAsString().contains('overflowed')) previous?.call(e); // the test font is wider than SF
    };
    addTearDown(() => FlutterError.onError = previous);
    phone = FakePhone();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          startRouteProvider.overrideWithValue(start),
          speechInputProvider.overrideWithValue(speech),
          reminderSchedulerProvider.overrideWithValue(phone),
        ],
        child: const AtriumApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    c = ProviderScope.containerOf(tester.element(find.byType(AtriumApp)));
  }

  Future<void> tap(WidgetTester tester, int n, int seq) async {
    c.read(podTapProvider.notifier).seen(PodTap(sequence: seq, count: n, time: 0));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('two taps listen, what is said shows, and Save keeps it', (tester) async {
    final speech = FakeSpeech();
    await open(tester, speech);
    await tap(tester, 2, 1);
    expect(speech.listens, 1);
    expect(find.text('Listening\u2026'), findsOneWidget);
    // Two more while it is open: nothing new.
    await tap(tester, 2, 2);
    expect(speech.listens, 1);
    speech.said.add(('start a run', false));
    await tester.pump();
    speech.said.add(('start a run', true));
    await tester.pump();
    expect(find.text('Start a workout \u00b7 Run'), findsOneWidget);
    await tester.tap(find.text('Start'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(workoutProvider)?.sport, 'Run');
    c.read(workoutProvider.notifier).close();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('three taps start a workout from any tab', (tester) async {
    await open(tester, FakeSpeech(), start: '/settings');
    await tap(tester, 3, 1);
    expect(c.read(workoutProvider)?.sport, 'Workout');
    c.read(workoutProvider.notifier).close();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('silence is said, and the microphone starts again', (tester) async {
    final speech = FakeSpeech();
    await open(tester, speech);
    await tap(tester, 2, 1);
    speech.said.add(('', true));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Nothing heard'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Speak'));
    await tester.pump();
    expect(speech.listens, 2);
    expect(find.textContaining('Nothing heard'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a phone that cannot listen says so', (tester) async {
    await open(tester, FakeSpeech('unavailable'));
    await tap(tester, 2, 1);
    expect(find.textContaining('offline'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('behind another app a tap shows a notification, and opening it does the job', (tester) async {
    final speech = FakeSpeech();
    await open(tester, speech);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    c.read(podTapProvider.notifier).seen(const PodTap(sequence: 1, count: 2, time: 0));
    c.read(podTapProvider.notifier).seen(const PodTap(sequence: 2, count: 3, time: 0));
    expect(phone.shown, ['tell', 'workout']);
    expect(speech.listens, 0);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    phone.taps.add('tell');
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(speech.listens, 1);
    await tester.pumpWidget(const SizedBox());
  });
}
