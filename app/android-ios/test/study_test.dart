// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:atrium/core/config.dart';
import 'package:atrium/features/research/data/raw_recorder.dart';
import 'package:atrium/features/research/data/raw_store.dart';
import 'package:atrium/features/research/data/study_recorder.dart';
import 'package:atrium/features/research/domain/raw_packets.dart';
import 'package:atrium/features/research/domain/study.dart';
import 'package:atrium/features/research/domain/vibration.dart';
import 'package:atrium/features/research/presentation/recordings_view.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// [n] samples of a [hz] tone on gravity from sample [index].
Uint8List packet(int seq, int index, {int n = 115, double hz = 440, bool gap = false}) {
  final b = ByteData(14 + n * 2)
    ..setUint16(0, seq, Endian.little)
    ..setUint16(2, 3840, Endian.little)
    ..setUint32(4, 5000 + index * 1000 ~/ 3840, Endian.little)
    ..setUint32(8, index, Endian.little)
    ..setUint8(12, 10)
    ..setUint8(13, gap ? 1 : 0);
  for (var i = 0; i < n; i++) {
    b.setInt16(14 + i * 2, (16000 + 500 * math.sin(2 * math.pi * hz * (index + i) / 3840)).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}

Uint8List file(Iterable<(int, Uint8List)> records) =>
    Uint8List.fromList([...RawFile.magic, for (final (i, r) in records.indexed) ...RawFile.record(r.$1, r.$2, 1000 + i * 30)]);

/// How strong [hz] is in a WAV's samples (a single DFT bin), over the middle of the file.
double tone(Uint8List wav, double hz) {
  final b = ByteData.sublistView(wav, 44);
  final n = b.lengthInBytes ~/ 2;
  var re = 0.0;
  var im = 0.0;
  for (var i = n ~/ 4; i < n * 3 ~/ 4; i++) {
    final v = b.getInt16(i * 2, Endian.little);
    re += v * math.cos(2 * math.pi * hz * i / wavRate);
    im += v * math.sin(2 * math.pi * hz * i / wavRate);
  }
  return math.sqrt(re * re + im * im) / (n / 4);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a vibration packet reads back', () {
    final p = VibrationPacket.parse(packet(7, 230, gap: true))!;
    expect((p.sequence, p.rateHz, p.index, p.mode, p.gap, p.samples.length), (7, 3840, 230, 10, true, 115));
    expect(VibrationPacket.parse(Uint8List(13)), isNull);
  });

  test('the WAV keeps the pitch and the length, and drops gravity', () {
    final wav = vibrationWav(file([for (var i = 0; i < 67; i++) (RawChar.vibrationData, packet(i, i * 115))]))!;
    expect(ascii.decode(wav.sublist(0, 4)), 'RIFF');
    final h = ByteData.sublistView(wav);
    expect(h.getUint32(24, Endian.little), 16000);
    expect(h.getUint32(40, Endian.little), wav.length - 44);
    expect((wav.length - 44) / 2 / 16000, closeTo(67 * 115 / 3840, 0.001));
    expect(tone(wav, 440), greaterThan(18000));
    // The image a careless resampler leaves at 3840 - 440 Hz.
    expect(tone(wav, 3400), lessThan(200));
    expect(tone(wav, 0), lessThan(200));
  });

  test('a lost packet leaves its time in the WAV', () {
    final all = vibrationWav(file([for (var i = 0; i < 40; i++) (RawChar.vibrationData, packet(i, i * 115))]))!;
    final lost = vibrationWav(
      file([
        for (var i = 0; i < 40; i++)
          if (i != 20) (RawChar.vibrationData, packet(i, i * 115)),
      ]),
    )!;
    expect(lost.length, all.length);
  });

  test('no vibration, no WAV', () => expect(vibrationWav(file(const [])), isNull));

  test('words right', () {
    expect(wordsRight('start a run', 'Start a run.'), 1);
    expect(wordsRight('start a run', 'start the run'), closeTo(2 / 3, 1e-9));
    expect(wordsRight('start a run', ''), 0);
    expect(wordsRight('run', 'one two three four'), 0);
  });

  test('every kind has cues and a talking clip has a script', () {
    for (final k in StudyKind.values) {
      expect(k.seconds, inInclusiveRange(20, 90), reason: k.name);
    }
    expect(StudyKind.talking.script, startsWith('Log that I had lunch'));
  });

  group('recorder', () {
    late Directory dir;
    late ProviderContainer c;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('atrium_study');
      c = ProviderContainer(overrides: [rawStoreProvider.overrideWith((ref) async => RawStore(dir))]);
    });
    tearDown(() {
      c.dispose();
      dir.deleteSync(recursive: true);
    });

    test('a clip runs through its cues, is saved with its label and exports', () async {
      FakeAsync().run((async) {
        c.listen(studyProvider, (_, _) {});
        c.read(studyProvider.notifier).start(StudyKind.jaw, person: 3);
        async.elapse(const Duration(seconds: 4));
        expect(c.read(studyProvider).cue, 1);
        async.elapse(const Duration(seconds: 60));
        expect(c.read(studyProvider).running, isFalse);
        expect(c.read(studyProvider).error, isNull);
      });
      final s = c.read(studyProvider).saved!;
      expect((s.label, s.person, s.demo), ('jaw', 3, true));
      expect(s.vibrationSamples, greaterThan(47 * 3800));
      expect(s.vibrationMissed, 0);
      // The same from the file alone, as after a crash.
      final again = RawFile.stats(s.file.readAsBytesSync());
      expect((again.label, again.person, again.vibrationSamples), ('jaw', 3, s.vibrationSamples));
      expect(studyTitle(s), 'Jaw clench, person 3 · ');

      final out = Directory('${dir.path}/out');
      final files = await writeSessionExport(s, out);
      expect(files.map((f) => f.path.split('jaw-p3-demo').last), ['-vibration.csv', '-cues.csv', '.wav', '.bin']);
      final cues = files[1].readAsLinesSync();
      expect(cues.length, 1 + 16);
      expect(cues[2], endsWith('"Clench"'));
    });

    test('stopping early keeps the clip', () {
      FakeAsync().run((async) {
        c.listen(studyProvider, (_, _) {});
        c.read(studyProvider.notifier).start(StudyKind.still, person: 1);
        async.elapse(const Duration(seconds: 10));
        c.read(studyProvider.notifier).stop();
        async.elapse(const Duration(seconds: 1));
        expect(c.read(studyProvider).saved!.label, 'still');
      });
    });

    test('a silent pod ends the clip and leaves no file', () {
      final quiet = _Quiet();
      final d = ProviderContainer(overrides: [rawStoreProvider.overrideWith((ref) async => RawStore(dir)), vibrationSourceProvider.overrideWithValue(quiet)]);
      addTearDown(d.dispose);
      FakeAsync().run((async) {
        d.listen(studyProvider, (_, _) {});
        d.read(studyProvider.notifier).start(StudyKind.still, person: 1);
        async.elapse(const Duration(seconds: 10));
        expect(d.read(studyProvider).running, isFalse);
        expect(d.read(studyProvider).error, contains('no signal'));
        expect(d.read(studyProvider).saved, isNull);
      });
      expect(quiet.stopped, 1, reason: 'the pod goes back to its usual mode');
      expect(dir.listSync().where((f) => f.path.endsWith('.bin')), isEmpty);
    });
  }, skip: kRealData); // needs a pod

  test('without a pod the real build says so and records nothing', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.listen(studyProvider, (_, _) {});
    await c.read(studyProvider.notifier).start(StudyKind.still, person: 1);
    expect(c.read(studyProvider).running, isFalse);
    expect(c.read(studyProvider).error, contains('Wear your pod'));
  }, skip: !kRealData);
}

class _Quiet implements VibrationSource {
  int stopped = 0;
  @override
  bool get demo => false;
  @override
  Stream<Uint8List> get packets => const Stream.empty();
  @override
  Stream<bool> get connected => const Stream.empty();
  @override
  Future<void> start() async {}
  @override
  Future<void> stop() async => stopped++;
}
