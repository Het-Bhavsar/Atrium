// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/features/day/domain/command.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Messages, web searches and questions (#36) go to the phone's own apps with the words filled in. Atrium has no
/// server for them, sends nothing by itself and keeps no copy: the person presses Send, or closes the other app.
abstract interface class HandOff {
  /// False when the phone has no app for it.
  Future<bool> open(HandOffCommand c);
}

final handOffProvider = Provider<HandOff>((ref) => const PhoneHandOff());

class PhoneHandOff implements HandOff {
  const PhoneHandOff();

  @override
  Future<bool> open(HandOffCommand c) async {
    try {
      final link = handOffLink(c);
      if (link != null) return await launchUrl(link, mode: LaunchMode.externalApplication);
      // Another chat app, or an AI app: the share sheet lists the ones on this phone.
      await SharePlus.instance.share(ShareParams(text: c.text));
      return true;
    } on Object {
      return false;
    }
  }
}

/// The link that opens [c], or null when the share sheet does it.
Uri? handOffLink(HandOffCommand c) => switch (c) {
  // "?&body=" is the form both iOS and Android take. A name can't be filled in without reading the contacts, so only
  // a number is; the person picks anyone else in Messages.
  MessageCommand(otherApp: false) => Uri.parse('sms:${phoneNumber(c.to) ?? ''}?&body=${Uri.encodeComponent(c.text)}'),
  SearchCommand() => Uri.https('duckduckgo.com', '/', {'q': c.text}),
  _ => null,
};

/// [to] as a number to dial, or null when it is a name.
String? phoneNumber(String to) {
  final n = to.replaceAll(RegExp(r'[\s().-]'), '');
  return RegExp(r'^\+?\d{3,15}$').hasMatch(n) ? n : null;
}
