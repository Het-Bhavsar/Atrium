// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';
import 'dart:math' as math;

import 'package:atrium/core/theme/tokens.dart';
import 'package:atrium/core/widgets/components.dart';
import 'package:atrium/core/widgets/scaffolds.dart';
import 'package:atrium/features/agents/data/agents_provider.dart';
import 'package:atrium/features/agents/domain/agents.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/domain/entry.dart';
import 'package:atrium/features/day/presentation/day_widgets.dart';
import 'package:atrium/features/device/presentation/device_sheets.dart';
import 'package:atrium/features/device/presentation/device_widgets.dart';
import 'package:atrium/features/settings/presentation/settings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Agents tab: let an agent the person already uses read their day, and ask before it changes anything.
class AgentsView extends ConsumerStatefulWidget {
  const AgentsView({super.key});

  @override
  ConsumerState<AgentsView> createState() => _AgentsViewState();
}

class _AgentsViewState extends ConsumerState<AgentsView> {
  Timer? _poll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Asked for again while this tab shows, only when an agent is connected.
    _poll?.cancel();
    if (!TickerMode.valuesOf(context).enabled) return;
    void look() {
      if (ref.read(agentsProvider).links.isNotEmpty) unawaited(ref.read(agentsProvider.notifier).refresh());
    }

    Future.microtask(() => mounted ? look() : null);
    _poll = Timer.periodic(const Duration(seconds: 20), (_) => look());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _answer(AgentRequest r, {required bool allow}) async {
    unawaited(HapticFeedback.lightImpact());
    final said = await ref.read(agentsProvider.notifier).answer(r, allow: allow);
    if (said != null && mounted) showAtriumToast(context, said);
  }

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    final a = ref.watch(agentsProvider);
    final off = ref.watch(agentServiceProvider) == null;
    final now = ref.watch(clockProvider)();
    final names = {for (final k in agentKinds) k.name};
    final others = [
      for (final l in a.links)
        if (!names.contains(l.name) || l.name == 'Another agent') l,
    ];

    return PlainPage(
      title: 'Agents',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            off ? 'Soon the agent you already use can read your day and act on it.' : 'Let the agent you already use read your day and act on it.',
            style: AtriumType.serifAt(23, color: t.ink, height: 1.3),
          ),
        ),
        if (off)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(
              'This version of Atrium has no online connector, so nothing can be connected and nothing leaves your phone.',
              style: AtriumType.secondary(t.ink2).copyWith(fontSize: 15),
            ),
          ),
        if (a.problem != null)
          NoticeCard(icon: 'info', title: 'Agents are out of reach', body: a.problem!, onTap: () => unawaited(ref.read(agentsProvider.notifier).refresh())),
        _Resize(
          child: AnimatedSwitcher(
            duration: Motion.of(context, const Duration(milliseconds: 380)),
            child: a.requests.isEmpty
                ? const SizedBox(width: double.infinity)
                : _Ask(
                    key: ValueKey(a.requests.first.id),
                    request: a.requests.first,
                    more: a.requests.length - 1,
                    now: now,
                    onAnswer: ({required allow}) => unawaited(_answer(a.requests.first, allow: allow)),
                  ),
          ),
        ),
        const SizedBox(height: Space.s),
        ListGroup(
          children: [
            for (final k in agentKinds)
              if (k.name == 'Another agent') ...[
                for (final l in others) _AgentRow(name: l.name, kind: k, link: l, off: off, now: now),
                _AgentRow(name: k.name, kind: k, off: off, now: now),
              ] else
                _AgentRow(name: k.name, kind: k, link: a.links.where((l) => l.name == k.name).firstOrNull, off: off, now: now),
          ],
        ),
        if (!off) ...[
          const SectionHeader('What agents can see'),
          ListGroup(
            children: [
              for (final k in ShareKind.values)
                ListRow(
                  title: k.title,
                  subtitle: k.detail,
                  trailing: AtriumSwitch(
                    value: a.can.contains(k),
                    label: k.title,
                    onChanged: (on) => ref.read(agentsProvider.notifier).allow(k, on: on),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, Space.m, 4, 0),
            child: Text(
              'With an agent connected, a copy of these parts of today is kept online for it to read. Your name, age and pod are never in it. Disconnect the last agent and the copy is deleted.',
              style: AtriumType.secondary(t.ink2),
            ),
          ),
        ],
        if (a.events.isNotEmpty) ...[
          const SectionHeader('Lately'),
          ListGroup(
            children: [for (final e in a.events.take(8)) ListRow(title: e.text, value: sameDayAs(e.at, now) ? clockOf(e.at) : dayName(e.at, now))],
          ),
        ],
      ],
    );
  }
}

bool sameDayAs(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// One request at a time, in the agent's name, with two plain answers.
class _Ask extends StatelessWidget {
  const _Ask({required this.request, required this.more, required this.now, required this.onAnswer, super.key});
  final AgentRequest request;
  final int more;
  final DateTime now;
  final void Function({required bool allow}) onAnswer;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    final r = request;
    final at = r.at;
    final day = at == null ? '' : dayName(at, now);
    return Padding(
      padding: const EdgeInsets.only(top: Space.m, bottom: Space.s),
      child: AtriumCard(
        padding: const EdgeInsets.all(Space.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(more > 0 ? '${r.agent} asks, and $more more after this' : '${r.agent} asks', style: AtriumType.secondary(t.ink2)),
            const SizedBox(height: Space.xs),
            Text(
              at != null
                  ? 'Set a reminder for ${day == 'Today' || day == 'Tomorrow' ? day.toLowerCase() : day} at ${clockOf(at)}?'
                  : 'Add this ${r.entry!.label.toLowerCase()} to your day?',
              style: AtriumType.serifAt(23, color: t.ink, height: 1.22),
            ),
            const SizedBox(height: 6),
            Text('\u201c${r.text}\u201d', style: AtriumType.body(t.ink)),
            const SizedBox(height: Space.l),
            Row(
              children: [
                Expanded(child: GreyButton('No', onPressed: () => onAnswer(allow: false))),
                const SizedBox(width: 10),
                Expanded(child: PrimaryButton('Allow', onPressed: () => onAnswer(allow: true))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AgentRow extends ConsumerWidget {
  const _AgentRow({required this.name, required this.kind, required this.off, required this.now, this.link});
  final String name;
  final AgentKind kind;
  final AgentLink? link;
  final bool off;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AtriumColors.of(context);
    final l = link;
    final ready = kind.steps != null && !off;
    final read = l?.lastRead;
    return ListRow(
      title: name,
      subtitle: l == null
          ? kind.maker
          : read == null
          ? 'Has not read anything yet'
          : 'Last read ${dayName(read, now).toLowerCase()} at ${clockOf(read)}',
      onTap: l != null
          ? () => _showConnected(context, ref, l)
          : ready
          ? () => showConnectSheet(context, kind)
          : null,
      trailing: l != null
          ? Text('Connected', style: AtriumType.bodyStrong(t.green).copyWith(fontSize: 14))
          : ready
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(color: t.button, borderRadius: BorderRadius.circular(Radii.pill)),
              child: Text('Connect', style: AtriumType.bodyStrong(t.buttonInk).copyWith(fontSize: 14, height: 1.2)),
            )
          : Text('Not yet', style: AtriumType.secondary(t.ink2)),
    );
  }

  static Future<void> _showConnected(BuildContext context, WidgetRef ref, AgentLink l) => showAtriumSheet<void>(
    context,
    title: '${l.name} is connected',
    paragraphs: const ['It can read what you allow, and it asks before it changes anything.'],
    top: _LightArch(to: l.name, done: true),
    actions: (sheet) => [
      PrimaryButton('Done', onPressed: () => Navigator.pop(sheet)),
      PlainButton(
        'Disconnect',
        color: AtriumColors.of(context).red,
        onPressed: () async {
          Navigator.pop(sheet);
          final ok = await ref.read(agentsProvider.notifier).disconnect(l.id);
          if (!context.mounted) return;
          showAtriumToast(context, ok ? '${l.name} can no longer read your day' : ref.read(agentsProvider).problem ?? 'That did not work. Try again.');
        },
      ),
    ],
  );
}

Future<void> showConnectSheet(BuildContext context, AgentKind kind) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true,
  backgroundColor: AtriumColors.of(context).bg,
  barrierColor: AtriumColors.of(context).scrim,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
  builder: (_) => _ConnectSheet(kind),
);

/// Light crosses an arch from Atrium to the agent; then the address to give it.
class _ConnectSheet extends ConsumerStatefulWidget {
  const _ConnectSheet(this.kind);
  final AgentKind kind;

  @override
  ConsumerState<_ConnectSheet> createState() => _ConnectSheetState();
}

class _ConnectSheetState extends ConsumerState<_ConnectSheet> {
  bool _busy = false;
  String? _address;
  String? _problem;

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final wait = Future<void>.delayed(Motion.of(context, const Duration(milliseconds: 1150)));
    final address = await ref.read(agentsProvider.notifier).connect(widget.kind.name);
    await wait;
    if (!mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    setState(() {
      _busy = false;
      _address = address;
      if (address == null) _problem = ref.read(agentsProvider).problem ?? 'That did not work. Try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    final name = widget.kind.name;
    final address = _address;
    final done = address != null;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(22, 26, 22, MediaQuery.paddingOf(context).bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            done
                ? address.isEmpty
                      ? '$name is connected'
                      : 'One step left'
                : 'Connect $name',
            style: AtriumType.serifAt(30, color: t.ink),
          ),
          const SizedBox(height: Space.s),
          Text(
            done
                ? address.isEmpty
                      ? 'It can read what you allow, and it asks before it changes anything. This is the demo, so nothing was sent.'
                      : widget.kind.steps!
                : 'It will see only what you switch on under \u201cWhat agents can see\u201d. A copy of those parts goes online for it. You can stop it at any time.',
            style: AtriumType.body(t.ink2),
          ),
          _LightArch(to: name, done: done, running: _busy),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.m),
              child: Text(_problem!, style: AtriumType.body(t.red)),
            ),
          if (done && address.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(Space.l),
              decoration: BoxDecoration(color: t.card, borderRadius: BorderRadius.circular(Radii.card)),
              child: Text(address, maxLines: 2, overflow: TextOverflow.ellipsis, style: AtriumType.secondary(t.ink)),
            ),
            const SizedBox(height: Space.s),
            Text('Anyone with this address can read what you share, so give it to $name only.', style: AtriumType.secondary(t.ink2)),
            const SizedBox(height: Space.l),
          ],
          PrimaryButton(
            _busy
                ? 'Connecting'
                : !done
                ? 'Connect'
                : address.isEmpty
                ? 'Done'
                : 'Copy address',
            onPressed: _busy
                ? null
                : !done
                ? _connect
                : () async {
                    if (address.isNotEmpty) await Clipboard.setData(ClipboardData(text: address));
                    if (!context.mounted) return;
                    if (address.isNotEmpty) showAtriumToast(context, 'Address copied');
                    Navigator.pop(context);
                  },
          ),
        ],
      ),
    );
  }
}

class _LightArch extends StatelessWidget {
  const _LightArch({required this.to, this.done = false, this.running = false});
  final String to;
  final bool done;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final t = AtriumColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, Space.m, 4, Space.l),
      child: Column(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: done || running ? 1 : 0),
            duration: Motion.of(context, const Duration(milliseconds: 1150)),
            curve: const Cubic(0.5, 0, 0.2, 1),
            builder: (_, v, _) => SizedBox(
              height: 150,
              width: double.infinity,
              child: CustomPaint(painter: _LightArchPainter(v, t.track, t.green)),
            ),
          ),
          const SizedBox(height: Space.s),
          Row(
            children: [
              Expanded(child: Text('Atrium', style: AtriumType.bodyStrong(t.ink).copyWith(fontSize: 15))),
              Text(to, style: AtriumType.bodyStrong(t.ink).copyWith(fontSize: 15)),
            ],
          ),
        ],
      ),
    );
  }
}

class _LightArchPainter extends CustomPainter {
  _LightArchPainter(this.t, this.track, this.light);
  final double t;
  final Color track;
  final Color light;

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.min(115.0, s.width / 2 - 20);
    final c = Offset(s.width / 2, r + 4);
    final path = Path()
      ..moveTo(c.dx - r, s.height)
      ..lineTo(c.dx - r, c.dy)
      ..arcTo(Rect.fromCircle(center: c, radius: r), math.pi, math.pi, false)
      ..lineTo(c.dx + r, s.height);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = track;
    canvas.drawPath(path, p);
    if (t <= 0) return;
    final m = path.computeMetrics().first;
    canvas.drawPath(
      m.extractPath(0, m.length * t),
      p
        ..color = light
        ..strokeWidth = 5,
    );
    if (t < 1) {
      final at = m.getTangentForOffset(m.length * t)!.position;
      canvas
        ..drawCircle(
          at,
          16,
          Paint()
            ..shader = RadialGradient(colors: [light.withValues(alpha: 0.5), light.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: at, radius: 16)),
        )
        ..drawCircle(at, 6, Paint()..color = light);
    }
  }

  @override
  bool shouldRepaint(_LightArchPainter old) => old.t != t || old.track != track || old.light != light;
}

/// Grows and shrinks smoothly with its child. Not at all with Reduce Motion: an [AnimatedSize] of no duration marks
/// itself for layout while it is being laid out, and the page fails.
class _Resize extends StatelessWidget {
  const _Resize({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Motion.reduced(context)
      ? child
      : AnimatedSize(duration: const Duration(milliseconds: 520), curve: Motion.ease, alignment: Alignment.topCenter, child: child);
}
