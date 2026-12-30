// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/core/app_state.dart';
import 'package:atrium/core/theme/app_theme.dart';
import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/features/onboarding/presentation/fit_figure.dart';
import 'package:atrium/features/onboarding/presentation/onboarding_widgets.dart';
import 'package:atrium/features/pod/domain/pod.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Onboarding (#24, #25, #26): where the pod goes. In the Home language: the drawing is the instruction, with
/// the pod lit on it; one serif sentence, the pad step in a line, one side switch.
class PlaceView extends ConsumerWidget {
  const PlaceView({super.key});

  static const _glasses = (title: 'Just above the arm', note: 'With glasses');
  static const _hollow = (title: 'In the temporal hollow', note: 'No glasses');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStateProvider);
    final t = AtriumColors.of(context);
    final g = s.glasses ?? false;
    final p = g ? _glasses : _hollow;
    final top = MediaQuery.paddingOf(context).top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: kLightBars,
      child: OnboardingScaffold(
        footerGap: 20,
        header: SizedBox(
          height: top + 452,
          child: Stack(
            fit: StackFit.expand,
            children: [
              FitFigure(glasses: g, side: s.side, alignment: const Alignment(0, -0.3), scale: 0.78),
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.6, 0.74],
                      colors: [Color(0x001A1A1D), AtriumColors.graphite],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: Space.gutter + 4,
                right: Space.gutter,
                bottom: 26,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.note, style: AtriumType.secondary(AtriumColors.onPhoto.withValues(alpha: 0.8)).copyWith(fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(p.title, style: AtriumType.serifAt(40, color: AtriumColors.onPhoto, height: 1.02).copyWith(letterSpacing: -0.8)),
                  ],
                ),
              ),
            ],
          ),
        ),
        content: [
          const SizedBox(height: 22),
          const StepsDots(6),
          StoryText(
            g
                ? 'Upright, window end up, at eyebrow level. The arm passes just under the pod, never across it.'
                : 'Upright, window end up, a thumb-width behind the corner of your eye, just above the cheekbone.',
          ),
          const SizedBox(height: 14),
          Text('Fresh pad first: press the pod into the card for three seconds, then lift.', style: AtriumType.secondary(t.ink2).copyWith(fontSize: 15)),
          const SizedBox(height: 26),
          Segmented<WearSide>(
            values: WearSide.values,
            labels: [for (final w in WearSide.values) w.label],
            selected: s.side,
            onChanged: (w) => ref.read(appStateProvider.notifier).update((st) => st.copyWith(side: w)),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text('Start on the side you sleep on less.', style: AtriumType.caption(t.ink3)),
          ),
          const Spacer(),
        ],
        footer: [PrimaryButton("It's in place", onPressed: () => context.push('/signal'))],
      ),
    );
  }
}
