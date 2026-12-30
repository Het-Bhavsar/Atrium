// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // With a plain FlutterActivity the health plugin fails to register ("cannot be cast to ComponentActivity"),
  // the app still starts, and Health Connect silently never works.
  test('the Android activity is one the health plugin can attach to', () {
    final src = File('android/app/src/main/kotlin/open/atrium/MainActivity.kt').readAsStringSync();
    expect(src, contains('class MainActivity : FlutterFragmentActivity()'));
  });
}
