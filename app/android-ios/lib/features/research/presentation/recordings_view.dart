// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:atrium/core/routes/app_router.dart';
import 'package:atrium/core/storage/storage_usage.dart';
import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/core/widgets/scaffolds.dart';
import 'package:atrium/features/day/data/speech_input.dart';
import 'package:atrium/features/device/presentation/device_sheets.dart';
import 'package:atrium/features/device/presentation/device_widgets.dart';
import 'package:atrium/features/research/data/raw_recorder.dart';
import 'package:atrium/features/research/data/raw_store.dart';
import 'package:atrium/features/research/domain/raw_packets.dart';
import 'package:atrium/features/research/domain/study.dart';
import 'package:atrium/features/research/domain/vibration.dart';
import 'package:atrium/features/settings/data/storage_provider.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// "3 h 12 min", "42 min", "40 s".
String durationLabel(Duration d) {
  if (d.inMinutes < 1) return '${d.inSeconds} s';
  if (d.inHours < 1) return '${d.inMinutes} min';
  return '${d.inHours} h ${d.inMinutes % 60} min';
}

String _when(DateTime? t) {
  if (t == null) return 'Unknown start';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${t.day} ${months[t.month - 1]}, ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

String _count(int n) {
  final s = '$n';
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// One line for the list: duration, samples and gaps.
String sessionLine(RawSession s) {
  final ppg = [for (final e in s.ppgSamples.entries) '${e.key} ${_count(e.value)}'].join(', ');
  final missed = s.ppgMissed + s.motionMissed + s.vibrationMissed;
  if (s.vibrationSamples > 0) {
    return [
      durationLabel(s.duration),
      'vibration ${_count(s.vibrationSamples)}',
      if (missed == 0) 'no gaps' else '$missed missed ${missed == 1 ? 'packet' : 'packets'}',
    ].join(' · ');
  }
  return [
    durationLabel(s.duration),
    if (ppg.isNotEmpty) ppg,
    'motion ${_count(s.motionSamples)}',
    if (missed == 0)
      'no gaps'
    else
      '$missed missed ${missed == 1 ? 'packet' : 'packets'} in ${s.ppgGaps + s.motionGaps} ${s.ppgGaps + s.motionGaps == 1 ? 'gap' : 'gaps'}',
  ].join(' · ');
}

/// Raw recordings: what is being recorded now, and every session on this phone, newest first.
class RecordingsView extends ConsumerWidget {
  const RecordingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rec = ref.watch(rawRecorderProvider);
    final sessions = ref.watch(rawSessionsProvider);
    final list = sessions.value ?? const <RawSession>[];
    final used = list.fold(0, (a, s) => a + s.bytes);
    return PlainPage(
      title: 'Raw recordings',
      back: 'Settings',
      children: [
        if (rec.capReached)
          const NoticeCard(
            icon: 'storage',
            title: 'Recording stopped at the limit',
            body: 'Raw recordings reached 500 MB, so recording stopped. Nothing was deleted. Export what you need, then delete recordings to record again.',
          ),
        if (rec.capReached) const SizedBox(height: Space.m),
        ListGroup(
          children: [
            ListRow(
              icon: 'wave',
              title: rec.recording ? 'Recording now' : (rec.enabled ? 'Waiting for the pod' : 'Recording is off'),
              subtitle: rec.recording ? sessionLine(rec.current!) : (rec.enabled ? 'Records whenever the pod is connected' : 'Turn it on in Settings'),
              value: rec.recording ? formatBytes(rec.current!.bytes) : null,
            ),
            ListRow(icon: 'storage', title: 'Stored', value: '${formatBytes(used)} of ${formatBytes(RawStore.defaultCapBytes)}'),
          ],
        ),
        const SizedBox(height: Space.m),
        ListGroup(
          children: [
            ListRow(
              icon: 'plus',
              title: 'Record a labelled clip',
              subtitle: 'Talking, chewing, snoring and more, on cue',
              chevron: true,
              onTap: () => context.pushDetail('/study'),
            ),
          ],
        ),
        const SectionHeader('Sessions'),
        if (sessions.isLoading && list.isEmpty)
          const ListGroup(children: [ListRow(title: 'Reading recordings…')])
        else if (list.isEmpty)
          const ListGroup(children: [ListRow(title: 'No recordings yet')])
        else
          ListGroup(
            children: [
              for (final s in list)
                ListRow(
                  title: '${studyTitle(s)}${_when(s.start)}${s.demo ? ' · demo' : ''}${s.open ? ' · recording' : ''}',
                  subtitle: sessionLine(s),
                  value: formatBytes(s.bytes),
                  chevron: !s.open,
                  onTap: s.open ? null : () => _showSession(context, ref, s),
                ),
            ],
          ),
        const ListFoot(
          "Each session is one connection: the pod's raw light and motion samples exactly as they arrived. Export gives decoded CSV for the light and motion samples and the raw session file; a labelled clip gives its vibration, cues and sound file. Gaps count notifications the phone missed, from the pod's sequence numbers.",
        ),
      ],
    );
  }

  static Future<void> _showSession(BuildContext context, WidgetRef ref, RawSession s) => showAtriumSheet<void>(
    context,
    title: '${studyTitle(s)}${_when(s.start)}',
    paragraphs: [
      [
        'Lasted ${durationLabel(s.duration)}.',
        if (s.ppgTotal > 0)
          'Light samples: ${[for (final e in s.ppgSamples.entries) '${e.key} ${_count(e.value)}'].join(', ')}${s.ppgRateHz != null ? ' at ${s.ppgRateHz} Hz' : ''}.',
        if (s.vibrationSamples > 0)
          'Vibration samples: ${_count(s.vibrationSamples)}, ${s.vibrationMissed} notifications missed.'
        else
          'Motion samples: ${_count(s.motionSamples)}.',
        if (s.vibrationSamples == 0) 'Missed: ${s.ppgMissed} light and ${s.motionMissed} motion notifications.',
        if (s.demo) "Recorded from the demo's synthetic signal, not a pod.",
      ].join(' '),
    ],
    actions: (sheet) => [
      PrimaryButton(
        'Export',
        onPressed: () {
          Navigator.pop(sheet);
          unawaited(exportSession(context, s).then((_) => ref.invalidate(storageUsageProvider)));
        },
      ),
      if (s.label == StudyKind.talking.name)
        GreyButton(
          'Try speech recognition',
          onPressed: () {
            Navigator.pop(sheet);
            unawaited(_score(context, ref, s));
          },
        ),
      DangerButton(
        'Delete',
        onPressed: () async {
          Navigator.pop(sheet);
          await ref.read(rawRecorderProvider.notifier).delete(s);
        },
      ),
    ],
  );
}

/// "Chewing, person 2 · ", or nothing for an ordinary recording.
String studyTitle(RawSession s) {
  final kind = StudyKind.values.asNameMap()[s.label];
  return kind == null ? '' : '${kind.title}, person ${s.person ?? 1} · ';
}

/// Plays the vibration of a Talking clip to the phone's offline recogniser and shows how much of the script it got.
Future<void> _score(BuildContext context, WidgetRef ref, RawSession s) async {
  final speech = ref.read(speechInputProvider);
  final wav = await compute(vibrationWav, await s.file.readAsBytes());
  String? heard;
  if (speech != null && wav != null) {
    final f = File('${(await getTemporaryDirectory()).path}/atrium-voice-test.wav');
    await f.writeAsBytes(wav, flush: true);
    heard = await speech.recognizeFile(f.path);
    if (f.existsSync()) f.deleteSync();
  }
  if (!context.mounted) return;
  if (heard == null) {
    showAtriumToast(context, 'This phone can\u2019t recognise speech from a file offline.');
    return;
  }
  final script = StudyKind.talking.script;
  await showAtriumSheet<void>(
    context,
    title: '${(wordsRight(script, heard) * 100).round()}% of the words right',
    paragraphs: [
      [if (heard.isEmpty) 'The phone heard no words.' else 'Heard: \u201c$heard\u201d'].join(),
      'Phone recognisers learn from microphones, not from skin, so a low number is expected. It is the starting point a trained recogniser has to beat.',
    ],
    actions: (sheet) => [PrimaryButton('Done', onPressed: () => Navigator.pop(sheet))],
  );
}

/// Writes the session's PPG and motion CSVs beside a copy of its raw file and opens the share sheet.
Future<void> exportSession(BuildContext context, RawSession s) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  try {
    final files = await writeSessionExport(s, Directory('${(await getTemporaryDirectory()).path}/atrium-raw-export'));
    await SharePlus.instance.share(
      ShareParams(
        files: [for (final f in files) XFile(f.path, mimeType: _mime(f.path))],
        subject: 'Atrium raw recording',
        sharePositionOrigin: origin,
      ),
    );
  } on Object {
    if (context.mounted) showAtriumToast(context, "Couldn't prepare the export. Try again.");
  }
}

String _mime(String path) => path.endsWith('.csv')
    ? 'text/csv'
    : path.endsWith('.wav')
    ? 'audio/wav'
    : 'application/octet-stream';

(String, String, Uint8List?) _clipFiles(Uint8List b) => (vibrationCsv(b), cuesCsv(b), vibrationWav(b));

/// A labelled clip exports `<id>-<label>-p<person>` as vibration CSV, cue CSV, WAV and `.bin`.
/// The export files for [s] in [dir] (emptied first): `<id>-ppg.csv`, `<id>-motion.csv` and `<id>.bin`.
Future<List<File>> writeSessionExport(RawSession s, Directory dir) async {
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  final bytes = await s.file.readAsBytes();
  if (s.label != null) {
    final (vibration, cues, wav) = await compute(_clipFiles, bytes);
    final name = '${dir.path}/${s.id}-${s.label}-p${s.person ?? 1}${s.demo ? '-demo' : ''}';
    return [
      await File('$name-vibration.csv').writeAsString(vibration, flush: true),
      await File('$name-cues.csv').writeAsString(cues, flush: true),
      if (wav != null) await File('$name.wav').writeAsBytes(wav, flush: true),
      await s.file.copy('$name.bin'),
    ];
  }
  final (ppg, motion) = bytes.length > 256 * 1024 ? await compute(sessionCsvs, bytes) : sessionCsvs(bytes);
  final name = s.demo ? '${s.id}-demo' : s.id;
  return [
    await File('${dir.path}/$name-ppg.csv').writeAsString(ppg, flush: true),
    await File('${dir.path}/$name-motion.csv').writeAsString(motion, flush: true),
    await s.file.copy('${dir.path}/$name.bin'),
  ];
}
