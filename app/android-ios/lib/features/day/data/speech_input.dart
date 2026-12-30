// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:io';

import 'package:atrium/features/pod/data/pod_api.g.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

/// Speech to text by the phone itself, offline only (`SpeechHost.swift`, `SpeechHost.kt`): no sound leaves the phone.
abstract interface class SpeechInput {
  /// Starts listening on the phone's microphone. Null when listening, else `denied` or `unavailable`.
  Future<String?> listen();
  Future<void> stop();

  /// Everything heard so far, and whether that was the last of it.
  Stream<(String, bool)> get words;

  /// What the recogniser hears in a WAV file. Null when this phone can't do it.
  Future<String?> recognizeFile(String path);
}

/// Null where there is no recogniser (tests); main sets the phone's.
final speechInputProvider = Provider<SpeechInput?>((ref) => null);

class PhoneSpeech implements SpeechInput, SpeechFlutterApi {
  PhoneSpeech() {
    SpeechFlutterApi.setUp(this);
  }

  final _host = SpeechHostApi();
  final _words = StreamController<(String, bool)>.broadcast();

  @override
  Stream<(String, bool)> get words => _words.stream;

  @override
  void onWords(String words, bool done) => _words.add((words, done));

  @override
  Future<String?> listen() async {
    try {
      if (Platform.isAndroid && !(await Permission.microphone.request()).isGranted) return 'denied';
      return await _host.listen();
    } on Object {
      return 'unavailable';
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _host.stop();
    } on Object {
      // Not listening.
    }
  }

  @override
  Future<String?> recognizeFile(String path) async {
    try {
      if (Platform.isAndroid && !(await Permission.microphone.request()).isGranted) return null;
      return await _host.recognizeFile(path);
    } on Object {
      return null;
    }
  }
}
