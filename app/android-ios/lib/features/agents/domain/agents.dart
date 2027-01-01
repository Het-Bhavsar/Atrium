// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/domain/entry.dart';
import 'package:atrium/features/day/domain/timeline.dart';
import 'package:atrium/features/insights/domain/metrics.dart';
import 'package:atrium/features/insights/domain/metrics_source.dart';
import 'package:flutter/foundation.dart' show immutable;

/// An agent service a person may already use.
@immutable
class AgentKind {
  const AgentKind(this.name, this.maker, {this.steps});
  final String name;
  final String maker;

  /// Where its connector address goes, or null while that service has no confirmed way to take one.
  final String? steps;
}

const List<AgentKind> agentKinds = [
  AgentKind('Grok Bot', 'xAI', steps: 'On grok.com open Connectors, choose New connector, then Custom, and paste this address.'),
  AgentKind('Claude Duet', 'Anthropic', steps: 'On claude.ai open Settings, then Connectors, choose Add custom connector and paste this address.'),
  AgentKind('Dots', 'OpenAI', steps: 'Add a custom connector in its settings and paste this address. Some plans do not offer this.'),
  AgentKind('Muse', 'Meta'),
  AgentKind('Gemini', 'Google'),
  AgentKind('Another agent', 'Any agent that takes a connector address', steps: 'Paste this address where your agent asks for a connector (MCP server).'),
];

/// What an agent may see, each its own switch.
enum ShareKind {
  sleep('Sleep', null),
  heart('Heart and HRV', null),
  workouts('Effort and workouts', null),
  log('Your day log', 'Meals, medicines and symptoms');

  const ShareKind(this.title, this.detail);
  final String title;
  final String? detail;
}

@immutable
class AgentLink {
  const AgentLink({required this.id, required this.name, this.lastRead});
  final String id;
  final String name;
  final DateTime? lastRead;
}

/// Something an agent wants done. Nothing happens until the person allows it.
@immutable
class AgentRequest {
  const AgentRequest({required this.id, required this.agent, required this.text, this.at, this.entry});
  final String id;
  final String agent;
  final String text;

  /// A reminder for this time.
  final DateTime? at;

  /// A line for the day log of this kind.
  final EntryKind? entry;
}

@immutable
class AgentEvent {
  const AgentEvent(this.text, this.at);
  final String text;
  final DateTime at;
}

/// What the connector knows: who is connected, what waits, what happened.
@immutable
class AgentUpdate {
  const AgentUpdate({this.links = const [], this.requests = const [], this.events = const []});
  final List<AgentLink> links;
  final List<AgentRequest> requests;
  final List<AgentEvent> events;

  /// Reads the connector's answer; anything malformed is left out.
  factory AgentUpdate.fromJson(Map<String, Object?> j) {
    DateTime? time(Object? ms) => ms is num ? DateTime.fromMillisecondsSinceEpoch(ms.toInt()) : null;
    List<Map<Object?, Object?>> list(Object? o) => [
      if (o is List)
        for (final x in o)
          if (x is Map) x,
    ];
    return AgentUpdate(
      links: [
        for (final a in list(j['agents']))
          if ((a['id'], a['name']) case (final String id, final String name)) AgentLink(id: id, name: name, lastRead: time(a['lastRead'])),
      ],
      requests: [
        for (final r in list(j['requests']))
          if ((r['id'], r['agent'], r['text']) case (final String id, final String agent, final String text))
            if ((time(r['at']), EntryKind.values.asNameMap()[r['entry']]) case (final at, final entry) when (at == null) != (entry == null))
              AgentRequest(id: id, agent: agent, text: text, at: at, entry: entry),
      ],
      events: [
        for (final e in list(j['log']))
          if ((e['text'], time(e['at'])) case (final String text, final DateTime at)) AgentEvent(text, at),
      ],
    );
  }
}

/// The copy an agent reads: only the parts switched on, rounded, without a name, an age or a pod id.
Map<String, Object?> sharedDay(MetricsSource d, DayLog log, Set<ShareKind> can, DateTime now) {
  final last = d.last;
  final known = !d.isEmpty;
  String date(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
  num? some(num v, {int digits = 0}) => v == 0 || !v.isFinite ? null : num.parse(v.toStringAsFixed(digits));
  final low = d.lowestHr;
  Object? usual(Metric m) {
    final u = d.usual[m];
    return u == null || u.mean == 0 ? null : {'from': u.lo.round(), 'to': u.hi.round()};
  }

  return {
    'date': date(d.today),
    if (known && (can.contains(ShareKind.sleep) || can.contains(ShareKind.heart))) 'recovery': some(last.recovery),
    if (known && can.contains(ShareKind.sleep))
      'sleep': {
        'score': some(last.sleepScore),
        'asleep_minutes': some(d.asleep),
        if (d.inBed > 0) ...{'from': clockLabel(d.bedMinute), 'to': clockLabel(d.wakeMinute)},
        if (d.hasStages)
          for (final s in SleepStage.values) '${s.name}_minutes': d.stageMinutes(s),
        'estimated': true,
      },
    if (known && can.contains(ShareKind.heart))
      'heart': {
        'resting_bpm': some(last.rhr),
        'resting_bpm_usual': usual(Metric.rhr),
        'hrv_ms': some(last.hrv),
        'hrv_ms_usual': usual(Metric.hrv),
        if (low != null) 'lowest_bpm': low.$1,
        'skin_temperature_change_c': d.days.length < 5 ? null : num.parse(last.tempDelta.toStringAsFixed(1)),
      },
    if (can.contains(ShareKind.workouts))
      'effort': {
        if (known) ...{'score': some(last.effort), 'active_minutes': last.active, 'steps': last.steps},
        'sessions': [
          for (final w in d.workouts) {'what': w.kind, 'at': clockLabel(w.startMinute), 'minutes': w.minutes, if (w.avgBpm > 0) 'average_bpm': w.avgBpm},
          for (final w in log.workouts)
            if (sameDay(w.start, now)) {'what': w.sport, 'at': clockLabel(w.start.hour * 60 + w.start.minute), 'minutes': (w.seconds / 60).round()},
        ],
      },
    if (can.contains(ShareKind.log))
      'log': [
        for (final e in log.entries)
          if (sameDay(e.at, now)) {'at': clockLabel(e.at.hour * 60 + e.at.minute), 'kind': e.kind.name, 'text': e.text},
      ],
  };
}
