// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';

import 'package:atrium/features/pod/data/pod_api.g.dart';
import 'package:flutter/widgets.dart';

/// Keeps the phone from locking while this is on screen. A locked phone pauses the app, and with it the pod's live
/// signals.
class KeepAwake extends StatefulWidget {
  const KeepAwake({required this.child, super.key});
  final Widget child;

  @override
  State<KeepAwake> createState() => _KeepAwakeState();
}

class _KeepAwakeState extends State<KeepAwake> {
  static int _count = 0;

  static void _set({required bool on}) => unawaited(ScreenHostApi().keepOn(on).catchError((Object _) {}));

  @override
  void initState() {
    super.initState();
    if (_count++ == 0) _set(on: true);
  }

  @override
  void dispose() {
    if (--_count == 0) _set(on: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
