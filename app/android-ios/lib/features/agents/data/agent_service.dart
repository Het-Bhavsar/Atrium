// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:atrium/features/agents/domain/agents.dart';

/// The connector between this phone and an agent (`app/agent-connector`).
abstract interface class AgentService {
  /// Connects [name] and returns the address to give it.
  Future<({String id, String address})> connect(String name);
  Future<void> disconnect(String id);

  /// Replaces the copy the agents read.
  Future<void> share(Map<String, Object?> day);
  Future<AgentUpdate> update();
  Future<void> answer(String requestId, {required bool allow});

  /// Deletes everything the connector holds for this phone.
  Future<void> forget();
}

/// A failure with a sentence for the person.
class AgentServiceException implements Exception {
  const AgentServiceException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The connector's address if readings may travel to it: https, or plain http to this machine while developing.
Uri? connectorUri(String address) {
  final u = Uri.tryParse(address);
  if (u == null || u.host.isEmpty) return null;
  // 10.0.2.2 is the computer, seen from the Android emulator.
  final here = const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(u.host);
  return u.isScheme('https') || u.isScheme('http') && here ? u : null;
}

class HttpAgentService implements AgentService {
  HttpAgentService(this.base, this.secret, {HttpClient? client}) : _http = client ?? (HttpClient()..connectionTimeout = const Duration(seconds: 10));
  final Uri base;

  /// 64 hex characters made on this phone; the only key to its copy.
  final String secret;
  final HttpClient _http;

  Future<Map<String, Object?>> _call(String method, String path, [Object? body]) async {
    final int status;
    final String text;
    try {
      final req = await _http.openUrl(method, base.resolve(path));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $secret');
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close().timeout(const Duration(seconds: 15));
      status = res.statusCode;
      text = await utf8.decodeStream(res).timeout(const Duration(seconds: 15));
    } on Exception {
      throw const AgentServiceException("Couldn't reach the agent connector. Check your internet connection.");
    }
    // Text first: a proxy's error page is not JSON.
    Object? j;
    try {
      j = jsonDecode(text);
    } on FormatException {
      j = null;
    }
    if (status >= 400) {
      final why = j is Map ? j['error'] : null;
      throw AgentServiceException(why is String ? why : 'The agent connector answered with an error ($status).');
    }
    if (j is! Map<String, Object?>) throw const AgentServiceException('The agent connector gave an answer Atrium could not read.');
    return j;
  }

  @override
  Future<({String id, String address})> connect(String name) async {
    final j = await _call('POST', '/v1/agents', {'name': name});
    if ((j['id'], j['address']) case (final String id, final String address)) return (id: id, address: address);
    throw const AgentServiceException('The agent connector gave an answer Atrium could not read.');
  }

  @override
  Future<void> disconnect(String id) => _call('DELETE', '/v1/agents/$id');
  @override
  Future<void> share(Map<String, Object?> day) => _call('PUT', '/v1/share', {'share': day});
  @override
  Future<AgentUpdate> update() async => AgentUpdate.fromJson(await _call('GET', '/v1/state'));
  @override
  Future<void> answer(String requestId, {required bool allow}) => _call('POST', '/v1/requests/$requestId', {'allow': allow});
  @override
  Future<void> forget() => _call('DELETE', '/v1/box');
}

/// The demo: one agent connected and asking, nothing sent anywhere.
class DemoAgentService implements AgentService {
  DemoAgentService(DateTime now)
    : _links = [AgentLink(id: 'demo-0', name: 'Grok Bot', lastRead: DateTime(now.year, now.month, now.day, 7, 2))],
      _requests = [AgentRequest(id: 'demo-ask', agent: 'Grok Bot', text: 'Wind down', at: _tonight(now))],
      _events = [
        AgentEvent('Grok Bot read your run', DateTime(now.year, now.month, now.day, 7, 51)),
        AgentEvent("Grok Bot read last night's sleep", DateTime(now.year, now.month, now.day, 7, 2)),
      ];

  static DateTime _tonight(DateTime now) {
    final t = DateTime(now.year, now.month, now.day, 22, 30);
    return t.isAfter(now) ? t : DateTime(now.year, now.month, now.day + 1, 22, 30);
  }

  List<AgentLink> _links;
  List<AgentRequest> _requests;
  List<AgentEvent> _events;
  int _n = 0;

  void _note(String text) => _events = [AgentEvent(text, DateTime.now()), ..._events];

  @override
  Future<({String id, String address})> connect(String name) async {
    final id = 'demo-${++_n}';
    _links = [..._links, AgentLink(id: id, name: name)];
    _note('You connected $name');
    return (id: id, address: '');
  }

  @override
  Future<void> disconnect(String id) async {
    for (final l in _links) {
      if (l.id == id) _note('You disconnected ${l.name}');
    }
    _links = [
      for (final l in _links)
        if (l.id != id) l,
    ];
    if (_links.isEmpty) _requests = [];
  }

  @override
  Future<void> share(Map<String, Object?> day) async {}
  @override
  Future<AgentUpdate> update() async => AgentUpdate(links: _links, requests: _requests, events: _events);

  @override
  Future<void> answer(String requestId, {required bool allow}) async {
    for (final r in _requests) {
      if (r.id == requestId) _note('${allow ? 'You allowed' : 'You said no to'} ${r.agent}: ${r.text}');
    }
    _requests = [
      for (final r in _requests)
        if (r.id != requestId) r,
    ];
  }

  @override
  Future<void> forget() async {
    _links = [];
    _requests = [];
    _events = [];
  }
}
