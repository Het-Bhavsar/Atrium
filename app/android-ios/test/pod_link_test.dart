// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'package:atrium/features/pod/data/log_record.dart';
import 'package:atrium/features/pod/data/pod_api.g.dart';
import 'package:atrium/features/pod/data/pod_link.dart';
import 'package:atrium/features/pod/data/pod_session.dart';
import 'package:atrium/features/pod/data/pod_taps.dart';
import 'package:atrium/features/pod/domain/pod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The phone's Bluetooth side, keeping what it was told.
class _Phone extends PodHostApi {
  final did = <String>[];
  bool old = false;
  @override
  Future<void> write(int characteristic, Uint8List value, bool withResponse) async {
    if (old && characteristic == Gatt.taps) throw PlatformException(code: 'not_found');
    did.add('write ${characteristic.toRadixString(16)} $value');
  }

  @override
  Future<void> setNotify(int characteristic, bool enabled) async => did.add('${enabled ? 'on' : 'off'} ${characteristic.toRadixString(16)}');
}

/// Log sync cursor rules and Fit Quality values, as the pod firmware defines them (ble_gatt.md rev 11).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a labelled clip listens first, then asks for the vibration mode, and stops listening at the end', () async {
    final phone = _Phone();
    final link = PodLink(host: phone);
    final got = <int>[];
    link.vibration().listen((p) => got.add(p.length));
    await link.startVibration();
    link
      ..onNotify(0x0207, Uint8List(16))
      ..onNotify(0x0204, Uint8List(80));
    await pumpEventQueue();
    await link.stopVibration();
    expect(phone.did, ['on 207', 'write 601 [10]', 'off 207']);
    expect(got, [16]);
  });

  test('taps: the setting is written, gestures arrive, and old pod software says no', () async {
    final phone = _Phone();
    final link = PodLink(host: phone);
    final seen = <PodTap>[];
    link.tapGestures().listen(seen.add);
    await link.setTaps(on: true);
    link
      ..onNotify(0x0402, Uint8List.fromList([1, 0, 2, 0, 0, 0, 0, 0]))
      ..onNotify(0x0402, Uint8List(3));
    await pumpEventQueue();
    expect(phone.did, ['on 402', 'write 606 [1]']);
    expect(seen.single.count, 2);
    phone.old = true;
    await expectLater(link.setTaps(on: true), throwsA(isA<PlatformException>()));
  });

  test('a reconnect that comes after the link was closed does nothing', () async {
    final c = ProviderContainer();
    final session = c.read(podSessionProvider.notifier);
    c.dispose();
    expect(await session.reconnect(), isFalse, reason: 'it used to read the closed state and throw');
  });

  test('sync starts at the cursor only while it is inside the ring', () {
    expect(PodLink.syncFrom(cursor: 12, oldest: 10, head: 20), 12);
    expect(PodLink.syncFrom(cursor: 20, oldest: 10, head: 20), 20);
    expect(PodLink.syncFrom(cursor: 4, oldest: 10, head: 20), 10, reason: 'pages before the oldest were overwritten');
    expect(PodLink.syncFrom(cursor: 90, oldest: 0, head: 3), 0, reason: 'a cursor past the head means another or reflashed pod');
  });

  test('the next cursor is the last whole page received', () {
    expect(PodLink.nextCursor(first: 10, bytes: 11 * 4096, cursor: 10), 20);
    expect(PodLink.nextCursor(first: 10, bytes: 3 * 4096, cursor: 10), 12, reason: 'stream ended early');
    expect(PodLink.nextCursor(first: 10, bytes: 0, cursor: 10), 10);
  });

  test('after a reboot, the last uptime run moves onto Unix time; earlier boots stay uptime', () {
    final log = [
      _t(1000), _t(1030), // Unix-stamped, before the reboot
      _t(500, up: true), _t(530, up: true), // an earlier boot
      _t(30, up: true), _t(60, up: true), _t(90, up: true), // this boot
    ];
    final out = PodLink.rebaseLastRun(log, uptimeNow: 100, unixNow: 1700000000);
    expect(out.map((e) => e.isUptime).toList(), [false, false, true, true, false, false, false]);
    expect(out.sublist(4).map((e) => e.time).toList(), [1699999930, 1699999960, 1699999990]);
    expect(out.sublist(0, 4).map((e) => e.time).toList(), [1000, 1030, 500, 530]);
  });

  test('no rebase when the last uptime run is past the clock reading or there is none', () {
    final log = [_t(30, up: true), _t(60, up: true)];
    expect(PodLink.rebaseLastRun(log, uptimeNow: 40, unixNow: 1700000000).every((e) => e.isUptime), isTrue);
    final unix = [_t(1000), _t(1030)];
    expect(PodLink.rebaseLastRun(unix, uptimeNow: 40, unixNow: 1700000000).map((e) => e.time), [1000, 1030]);
  });

  test('a missing Bluetooth permission says so, instead of blaming the pod', () {
    expect(podErrorText(PlatformException(code: 'SecurityException', message: 'Need android.permission.BLUETOOTH_SCAN permission')), bluetoothPermissionText);
  });

  test('link errors read in plain words', () {
    expect(podErrorText(PlatformException(code: 'connect_failed', message: 'Pairing not allowed')), contains('lifted from the Plinth'));
    expect(podErrorText(PlatformException(code: 'gatt_15', message: 'GATT error 15')), contains("isn't secured"));
    expect(podErrorText(PlatformException(code: 'gatt', message: 'Encryption is insufficient.')), contains("isn't secured"));
    expect(podErrorText(PlatformException(code: 'connect_failed', message: 'Peer removed pairing information')), contains('pair again within a minute'));
    expect(podErrorText(PlatformException(code: 'not_found', message: 'Pod x is not nearby')), contains('nearby'));
    expect(podErrorText(Exception('boom')), contains("Couldn't reach"));
  });

  test('q 255 means not measuring yet', () {
    expect(const FitQuality(q: 255, flags: 0).measuring, isFalse);
    expect(const FitQuality(q: 70, flags: 0x30).fitGood, isTrue);
  });
}

TimedEpoch _t(int time, {bool up = false}) => TimedEpoch(
  time,
  up,
  const Epoch(
    pulseBpm: 0,
    pulseConfidence: 0,
    onSkin: false,
    pulseFromIr: false,
    docked: false,
    charging: false,
    rmssdMs: 0,
    cleanDiffs: 0,
    activityClass: ActivityClass.still,
    activityMg: 0,
    mlcLevelMax: 0,
    pulsePresentS: 0,
    skinC: double.nan,
    steps: 0,
    pitchDeg: double.nan,
    rollDeg: double.nan,
    burstR: 0,
    burstConfidence: 0,
  ),
);
