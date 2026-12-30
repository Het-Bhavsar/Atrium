// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the system bars are clear, so Android draws no grey or black strip over a page', () {
    for (final bars in [kLightBars, kDarkBars]) {
      expect(bars.statusBarColor, Colors.transparent);
      expect(bars.systemNavigationBarColor, Colors.transparent);
    }
    expect(kLightBars.statusBarIconBrightness, Brightness.light);
    expect(kDarkBars.statusBarIconBrightness, Brightness.dark);
  });
}
