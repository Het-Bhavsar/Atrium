// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/core/widgets/keep_awake.dart';
import 'package:atrium/features/pod/data/pod_api.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the screen stays on while one is shown, and is let go with the last', (tester) async {
    final told = <bool>[];
    const channel = 'dev.flutter.pigeon.atrium.ScreenHostApi.keepOn';
    tester.binding.defaultBinaryMessenger.setMockMessageHandler(channel, (m) async {
      told.add((ScreenHostApi.pigeonChannelCodec.decodeMessage(m)! as List).single! as bool);
      return ScreenHostApi.pigeonChannelCodec.encodeMessage(<Object?>[null]);
    });
    Widget one(String k) => KeepAwake(key: ValueKey(k), child: const SizedBox());
    await tester.pumpWidget(Column(children: [one('a'), one('b')]));
    await tester.pumpWidget(Column(children: [one('b')]));
    expect(told, [true]);
    await tester.pumpWidget(const SizedBox());
    expect(told, [true, false]);
  });
}
