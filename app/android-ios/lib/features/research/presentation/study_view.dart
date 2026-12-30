// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';

import 'package:atrium/core/config.dart';
import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/core/widgets/keep_awake.dart';
import 'package:atrium/core/widgets/scaffolds.dart';
import 'package:atrium/features/device/presentation/device_widgets.dart';
import 'package:atrium/features/research/data/study_recorder.dart';
import 'package:atrium/features/research/domain/study.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Labelled clips: pick what to record and who wears the pod, then follow the cues.
class StudyView extends ConsumerStatefulWidget {
  const StudyView({super.key});

  @override
  ConsumerState<StudyView> createState() => _StudyViewState();
}

class _StudyViewState extends ConsumerState<StudyView> {
  int _person = 1;
  late final StudyRecorder _recorder = ref.read(studyProvider.notifier);
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // The cues can't be followed with the app out of sight, and the pod's vibration mode drains it.
    _life = AppLifecycleListener(onPause: () => unawaited(_recorder.stop()));
  }

  @override
  void dispose() {
    _life.dispose();
    Future.microtask(_recorder.stop);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(studyProvider);
    final t = AtriumColors.of(context);
    final kind = s.kind;
    if (kind != null) {
      final cue = kind.cues[s.cue];
      final next = s.cue + 1 < kind.cues.length ? kind.cues[s.cue + 1].text : null;
      return KeepAwake(
        child: PlainPage(
          title: kind.title,
          back: 'Recordings',
          children: [
            const SizedBox(height: Space.xl),
            Text(cue.say ? 'Read aloud' : 'Now', style: AtriumType.secondary(t.ink2)),
            const SizedBox(height: Space.s),
            Text(cue.say ? '\u201c${cue.text}\u201d' : cue.text, style: AtriumType.serifAt(34, color: t.ink, height: 1.15)),
            const SizedBox(height: Space.l),
            Text(
              '${s.left} s',
              style: AtriumType.serifAt(24, color: t.ink2).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
            const SizedBox(height: Space.s),
            Text(next == null ? 'Last one' : 'Next: $next', style: AtriumType.secondary(t.ink3)),
            const SizedBox(height: Space.xl),
            GreyButton('Stop', onPressed: () => unawaited(_recorder.stop())),
          ],
        ),
      );
    }
    return PlainPage(
      title: 'Labelled clips',
      back: 'Recordings',
      children: [
        if (s.error != null) ...[NoticeCard(icon: 'info', title: 'Recording ended early', body: s.error!), const SizedBox(height: Space.m)],
        if (s.error == null && s.saved != null) ...[
          NoticeCard(
            icon: 'check',
            title: 'Clip saved',
            body: '${StudyKind.values.byName(s.saved!.label!).title}, person ${s.saved!.person}. Find it under Raw recordings.',
          ),
          const SizedBox(height: Space.m),
        ],
        Text(
          'Atrium can\u2019t yet tell chewing, snoring or speech from the pod\u2019s signal. Clips of known things from several people are what it takes to teach and test it.',
          style: AtriumType.body(t.ink2),
        ),
        const SizedBox(height: Space.l),
        ListGroup(
          children: [
            ListRow(
              icon: 'person',
              title: 'Person $_person',
              subtitle: 'A number, not a name',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (label, by) in const [('\u2212', -1), ('+', 1)])
                    Semantics(
                      button: true,
                      label: by < 0 ? 'Previous person' : 'Next person',
                      child: Pressable(
                        onTap: () => setState(() => _person = (_person + by).clamp(1, 99)),
                        child: Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          child: ExcludeSemantics(child: Text(label, style: AtriumType.bodyStrong(t.ink).copyWith(fontSize: 22))),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SectionHeader('Record'),
        ListGroup(
          children: [
            for (final k in StudyKind.values)
              ListRow(
                title: k.title,
                subtitle: k.about,
                value: '${k.seconds} s',
                chevron: true,
                onTap: () => unawaited(_recorder.start(k, person: _person)),
              ),
          ],
        ),
        const ListFoot(
          'The clip holds what the pod\u2019s motion chip feels on the skin, which can include your voice. It stays on this phone until you export it. '
          'Ask the person first, and wear the pod off the Plinth. The pod measures no heart rate while a clip runs.'
          '${kRealData ? '' : ' The demo has no pod, so it records a made-up signal.'}',
        ),
      ],
    );
  }
}
