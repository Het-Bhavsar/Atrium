// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:convert';
import 'dart:io';

import 'package:atrium/core/config.dart';
import 'package:atrium/core/routes/app_router.dart';
import 'package:atrium/core/theme/app_theme.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/features/agents/data/agent_service.dart';
import 'package:atrium/features/agents/data/agents_provider.dart';
import 'package:atrium/features/agents/domain/agents.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/data/reminder_scheduler.dart';
import 'package:atrium/features/day/domain/entry.dart';
import 'package:atrium/features/insights/data/sample_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 29, 14, 20);

/// Records every call; [fail] makes the next ones fail as an unreachable connector does.
class FakeAgents extends DemoAgentService {
  FakeAgents() : super(_now);
  final List<String> calls = [];
  final List<Map<String, Object?>> shared = [];
  bool fail = false;

  void _call(String c) {
    if (fail) throw const AgentServiceException("Couldn't reach the agent connector. Check your internet connection.");
    calls.add(c);
  }

  @override
  Future<({String id, String address})> connect(String name) async {
    _call('connect $name');
    final r = await super.connect(name);
    return (id: r.id, address: 'https://example.test/a/key/mcp');
  }

  @override
  Future<void> disconnect(String id) async {
    _call('disconnect $id');
    await super.disconnect(id);
  }

  @override
  Future<void> share(Map<String, Object?> day) async {
    _call('share');
    shared.add(day);
  }

  @override
  Future<void> answer(String requestId, {required bool allow}) async {
    _call('answer $allow');
    await super.answer(requestId, allow: allow);
  }

  @override
  Future<void> forget() async {
    _call('forget');
    await super.forget();
  }
}

void main() {
  final d = SampleData.instance;
  final log = DayLog(
    entries: [Entry(id: 'a', at: _now, kind: EntryKind.medicine, text: 'Took 2 magnesium')],
  );

  group('what an agent reads', () {
    test('readings only go to an https connector, or to this machine', () {
      expect(connectorUri('https://agents.example.org')?.host, 'agents.example.org');
      expect(connectorUri('http://127.0.0.1:8790')?.port, 8790);
      for (final bad in ['http://agents.example.org', 'agents.example.org', 'ftp://127.0.0.1', '', 'http://127.0.0.1.evil.example']) {
        expect(connectorUri(bad), isNull, reason: bad);
      }
    });

    test('only the parts switched on', () {
      expect(sharedDay(d, log, {}, _now).keys, ['date']);
      expect(sharedDay(d, log, {ShareKind.heart}, _now).keys, ['date', 'recovery', 'heart']);
      expect(jsonEncode(sharedDay(d, log, AgentsState.defaults, _now)), isNot(contains('magnesium')), reason: 'the day log is off until switched on');
      expect(jsonEncode(sharedDay(d, log, {ShareKind.log}, _now)), contains('magnesium'));
    });

    test('always encodes, and never names the person, the age or the pod', () {
      final all = jsonEncode(sharedDay(d, log, ShareKind.values.toSet(), _now)).toLowerCase();
      for (final w in ['asha', '"age"', 'weight', '3f2a', 'nan', 'infinity']) {
        expect(all, isNot(contains(w)));
      }
    });
  });

  test('a malformed answer from the connector is left out, not fatal', () {
    final u = AgentUpdate.fromJson({
      'agents': [
        {'id': 'a', 'name': 'Grok Bot', 'lastRead': 'soon'},
        {'id': 1},
        'x',
      ],
      'requests': [
        {'id': 'r', 'agent': 'Grok Bot', 'text': 'x'}, // neither a time nor a kind
        {'id': 'r', 'agent': 'Grok Bot', 'text': 'x', 'entry': 'diagnosis'},
        {'id': 'ok', 'agent': 'Grok Bot', 'text': 'x', 'entry': 'note'},
      ],
      'log': 7,
    });
    expect(u.links.single.name, 'Grok Bot');
    expect(u.requests.single.id, 'ok');
    expect(u.events, isEmpty);
  });

  group('over HTTP', () {
    late HttpServer server;
    late HttpAgentService s;
    var status = 200;
    var body = '{}';
    setUp(() async {
      HttpOverrides.global = null; // the widget tests' binding answers every request with 400
      server = await HttpServer.bind('127.0.0.1', 0);
      server.listen((r) {
        r.response
          ..statusCode = status
          ..write(body)
          ..close();
      });
      s = HttpAgentService(Uri.parse('http://127.0.0.1:${server.port}'), 'a' * 64);
    });
    tearDown(() => server.close(force: true));

    Matcher says(String m) => throwsA(isA<AgentServiceException>().having((e) => e.message, 'message', m));

    test('a refusal shows the connector\'s own sentence; a proxy page never crashes the app', () async {
      (status, body) = (409, '{"error":"Ten agents is the most. Disconnect one first."}');
      await expectLater(s.connect('x'), says('Ten agents is the most. Disconnect one first.'));
      (status, body) = (502, '<html>Bad gateway</html>');
      await expectLater(s.update(), says('The agent connector answered with an error (502).'));
      (status, body) = (200, 'Internal Server Error');
      await expectLater(s.update(), says('The agent connector gave an answer Atrium could not read.'));
    });

    test('nobody there', () async {
      await server.close(force: true);
      await expectLater(s.update(), says("Couldn't reach the agent connector. Check your internet connection."));
    });
  });

  group('the page', () {
    late FakeAgents fake;
    late ProviderContainer c;

    Future<void> open(WidgetTester tester, {AgentService? service}) async {
      fake = FakeAgents();
      tester.view.physicalSize = const Size(1206, 2622);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final previous = FlutterError.onError;
      FlutterError.onError = (e) {
        if (!e.toString().contains('overflowed')) previous?.call(e); // the test font is wider than SF
      };
      addTearDown(() => FlutterError.onError = previous);
      c = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => _now),
          agentServiceProvider.overrideWithValue(service ?? fake),
          reminderSchedulerProvider.overrideWithValue(_Phone()),
        ],
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp.router(
            theme: buildTheme(Brightness.light),
            routerConfig: buildRouter(initial: '/agents'),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await c.read(agentsProvider.notifier).refresh();
      await tester.pumpAndSettle();
    }

    testWidgets('nothing happens until Allow; then the reminder is set', (tester) async {
      await open(tester);
      final before = c.read(dayLogProvider).reminders.length;
      expect(find.text('Set a reminder for today at 22:30?'), findsOneWidget);
      expect(c.read(dayLogProvider).reminders.length, before);
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();
      expect(c.read(dayLogProvider).reminders.last.text, 'Wind down');
      expect(c.read(dayLogProvider).reminders.last.at, DateTime(2026, 12, 29, 22, 30));
      expect(find.text('Allow'), findsNothing);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('No sets nothing', (tester) async {
      await open(tester);
      final before = c.read(dayLogProvider).reminders.length;
      await tester.tap(find.text('No'));
      await tester.pumpAndSettle();
      expect(fake.calls, contains('answer false'));
      expect(c.read(dayLogProvider).reminders.length, before);
    });

    testWidgets('an answer that did not arrive does nothing and says so', (tester) async {
      await open(tester);
      final before = c.read(dayLogProvider).reminders.length;
      fake.fail = true;
      await tester.tap(find.text('Allow'));
      await tester.pumpAndSettle();
      expect(c.read(dayLogProvider).reminders.length, before);
      expect(find.text('Agents are out of reach'), findsOneWidget);
      expect(find.text('Allow'), findsOneWidget, reason: 'still waiting');
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('connect shares first, then shows the address to give the agent', (tester) async {
      await open(tester);
      await tester.tap(find.text('Connect').first);
      await tester.pumpAndSettle();
      expect(find.text('Connect Claude Duet'), findsOneWidget);
      await tester.tap(find.widgetWithText(PrimaryButton, 'Connect'));
      await tester.pumpAndSettle();
      expect(fake.calls.where((x) => x != 'answer').toList(), containsAllInOrder(['share', 'connect Claude Duet']));
      expect(find.text('https://example.test/a/key/mcp'), findsOneWidget);
    });

    testWidgets('disconnecting the last one takes the copy down', (tester) async {
      await open(tester);
      await tester.tap(find.text('Grok Bot').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Disconnect'));
      await tester.pumpAndSettle();
      expect(c.read(agentsProvider).links, isEmpty);
      expect(fake.calls, containsAllInOrder(['disconnect demo-0', 'forget']));
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('switching a part off sends the smaller copy at once', (tester) async {
      await open(tester);
      c.read(agentsProvider.notifier).allow(ShareKind.sleep, on: false);
      await tester.pumpAndSettle();
      expect(fake.shared.last.containsKey('sleep'), isFalse);
      c.read(agentsProvider.notifier).allow(ShareKind.log, on: true);
      await tester.pumpAndSettle();
      expect(fake.shared.last.containsKey('log'), isTrue);
    });
  });

  test('a real build without a connector has no service at all', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(agentServiceProvider), kRealData ? isNull : isA<DemoAgentService>());
  });
}

class _Phone implements ReminderScheduler {
  @override
  Future<bool> allow() async => true;
  @override
  Future<void> replaceAll(List<Due> dues) async {}
  @override
  Future<void> showNow({required String title, required String body, required String payload}) async {}
  @override
  Stream<String> get opened => const Stream.empty();
}
