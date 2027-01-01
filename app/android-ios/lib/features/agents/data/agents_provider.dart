// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:math';

import 'package:atrium/core/config.dart';
import 'package:atrium/core/storage/local_store.dart';
import 'package:atrium/features/agents/data/agent_service.dart';
import 'package:atrium/features/agents/domain/agents.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/domain/command.dart';
import 'package:atrium/features/insights/data/metrics_provider.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String _box = 'agents';

/// The connector, or null in a real build made without one (`ATRIUM_AGENT_SERVICE`): nothing can be connected then.
final agentServiceProvider = Provider<AgentService?>((ref) {
  if (kAgentService.isNotEmpty) {
    final base = connectorUri(kAgentService);
    if (base == null) return null;
    final box = ref.watch(settingsBoxProvider);
    final saved = box?.get(_box);
    var secret = saved is Map ? saved['secret'] : null;
    if (secret is! String || secret.length != 64) {
      final r = Random.secure();
      secret = [for (var i = 0; i < 32; i++) r.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
      unawaited(box?.put(_box, {if (saved is Map) ...saved, 'secret': secret}));
    }
    return HttpAgentService(base, secret);
  }
  return kRealData ? null : DemoAgentService(ref.watch(clockProvider)());
});

@immutable
class AgentsState {
  const AgentsState({this.links = const [], this.requests = const [], this.events = const [], this.can = defaults, this.problem});
  final List<AgentLink> links;
  final List<AgentRequest> requests;
  final List<AgentEvent> events;

  /// What agents may see. It only matters once one is connected.
  final Set<ShareKind> can;

  /// Why the last exchange failed, for the page to show.
  final String? problem;

  static const Set<ShareKind> defaults = {ShareKind.sleep, ShareKind.heart, ShareKind.workouts};
}

final agentsProvider = NotifierProvider<AgentsNotifier, AgentsState>(AgentsNotifier.new);

/// Agents a person connected. With none, nothing is ever sent.
class AgentsNotifier extends Notifier<AgentsState> {
  Timer? _later;

  AgentService? get _service => ref.read(agentServiceProvider);

  @override
  AgentsState build() {
    ref
      ..onDispose(() => _later?.cancel())
      ..listen(metricsProvider, (_, _) => _shareSoon())
      ..listen(dayLogProvider, (_, _) => _shareSoon());
    final saved = ref.watch(settingsBoxProvider)?.get(_box);
    var can = AgentsState.defaults;
    var links = const <AgentLink>[];
    if (saved is Map) {
      if (saved['can'] case final List<Object?> l) {
        can = {
          for (final k in ShareKind.values)
            if (l.contains(k.name)) k,
        };
      }
      if (saved['links'] case final List<Object?> l) {
        links = [
          for (final x in l)
            if (x is Map)
              if ((x['id'], x['name']) case (final String id, final String name)) AgentLink(id: id, name: name),
        ];
      }
    }
    if (ref.watch(agentServiceProvider) == null) return AgentsState(can: can);
    // Someone who connected nothing never talks to the connector.
    if (links.isNotEmpty || !kRealData && kAgentService.isEmpty) Future.microtask(refresh);
    return AgentsState(can: can, links: links);
  }

  void _put(AgentsState s) {
    state = s;
    final box = ref.read(settingsBoxProvider);
    final old = box?.get(_box);
    unawaited(
      box?.put(_box, {
        if (old is Map && old['secret'] is String) 'secret': old['secret'],
        'can': [for (final k in s.can) k.name],
        'links': [
          for (final l in s.links) {'id': l.id, 'name': l.name},
        ],
      }),
    );
  }

  /// Runs [f] against the connector; a failure becomes [AgentsState.problem] and false.
  Future<bool> _try(Future<void> Function(AgentService s) f) async {
    final s = _service;
    if (s == null) return false;
    try {
      await f(s);
      return true;
    } on AgentServiceException catch (e) {
      if (ref.mounted) state = AgentsState(links: state.links, requests: state.requests, events: state.events, can: state.can, problem: e.message);
      return false;
    }
  }

  Future<void> _read(AgentService s) async {
    final u = await s.update();
    if (ref.mounted) _put(AgentsState(links: u.links, requests: u.requests, events: u.events, can: state.can));
  }

  Future<void> refresh() => _try(_read);

  /// The address to give the agent; empty in the demo, null when it failed.
  Future<String?> connect(String name) async {
    String? address;
    await _try((s) async {
      // The copy first, so the agent finds something on its first read.
      await s.share(_day());
      address = (await s.connect(name)).address;
      await _read(s);
    });
    return address;
  }

  Future<bool> disconnect(String id) => _try((s) async {
    await s.disconnect(id);
    await _read(s);
    // The last one gone: take the copy down too.
    if (state.links.isEmpty) await s.forget();
  });

  void allow(ShareKind k, {required bool on}) {
    _put(
      AgentsState(
        links: state.links,
        requests: state.requests,
        events: state.events,
        can: on ? {...state.can, k} : {...state.can}
          ..removeWhere((x) => !on && x == k),
      ),
    );
    if (state.links.isNotEmpty) unawaited(_try((s) => s.share(_day())));
  }

  /// Does what was asked, only on a yes. Returns a line saying what happened.
  Future<String?> answer(AgentRequest r, {required bool allow}) async {
    final ok = await _try((s) async {
      await s.answer(r.id, allow: allow);
      await _read(s);
    });
    if (!ok || !allow) return ok ? null : state.problem;
    final day = ref.read(dayLogProvider.notifier);
    final at = r.at;
    if (at != null) {
      final (reminder: _, :allowed) = await day.remind(RemindCommand(r.text, at: at));
      return allowed ? 'Reminder set' : 'Saved, but notifications are off. Turn them on in your phone\u2019s settings.';
    }
    day.log(LogCommand(r.entry!, r.text, ref.read(clockProvider)()));
    return 'Added to your day';
  }

  /// Delete all data and log out: the online copy and every agent's access go too.
  Future<void> forget() async {
    if (state.links.isNotEmpty) await _try((s) => s.forget());
    if (ref.mounted) _put(const AgentsState());
  }

  Map<String, Object?> _day() => sharedDay(ref.read(metricsProvider), ref.read(dayLogProvider), state.can, ref.read(clockProvider)());

  void _shareSoon() {
    if (state.links.isEmpty) return;
    _later?.cancel();
    _later = Timer(const Duration(seconds: 3), () => unawaited(_try((s) => s.share(_day()))));
  }
}
