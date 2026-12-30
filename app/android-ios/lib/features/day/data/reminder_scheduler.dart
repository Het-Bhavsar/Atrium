// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, immutable;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One notification to show, once or every day at that time.
@immutable
class Due {
  const Due({required this.id, required this.at, required this.daily, required this.title, this.body});

  factory Due.daily(String id, DateTime now, int hour, int minute, String title, {String? body}) {
    final today = DateTime(now.year, now.month, now.day, hour, minute);
    return Due(id: id, at: today.isAfter(now) ? today : DateTime(now.year, now.month, now.day + 1, hour, minute), daily: true, title: title, body: body);
  }

  final String id;
  final DateTime at;
  final bool daily;
  final String title;
  final String? body;
}

/// Shows reminders with the phone's own notifications. No server: the phone wakes itself.
abstract class ReminderScheduler {
  /// Asks for permission if it hasn't been asked yet; true when notifications will show.
  Future<bool> allow();

  /// Replaces everything scheduled with [dues].
  Future<void> replaceAll(List<Due> dues);

  /// Shows one now; opening it gives [payload] on [opened].
  Future<void> showNow({required String title, required String body, required String payload});

  /// The payload of a notification the person opened, also the one that started the app.
  Stream<String> get opened;
}

/// Null where there are no notifications (tests); main sets the phone's.
final reminderSchedulerProvider = Provider<ReminderScheduler?>((ref) => null);

/// iOS keeps the 64 soonest per app; repeating ones count once.
const int maxScheduled = 60;

class PhoneReminders implements ReminderScheduler {
  final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  final _opened = StreamController<String>.broadcast();
  Future<void>? _ready;
  Future<void> _queue = Future.value();

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Reminders',
      channelDescription: 'What you asked Atrium to remind you of',
      category: AndroidNotificationCategory.reminder,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } on Object catch (e) {
      debugPrint('time zone: $e'); // UTC then; the one-off times below are absolute and still right
    }
    await _p.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Permission is asked with the first reminder, not at launch.
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (r) => _open(r.payload),
    );
    final launch = await _p.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) _open(launch?.notificationResponse?.payload);
  }();

  void _open(String? payload) {
    if (payload != null && payload.isNotEmpty) _opened.add(payload);
  }

  @override
  Stream<String> get opened => _opened.stream;

  /// Outside the ids of the scheduled ones; a new one replaces the last.
  static const int _nowId = maxScheduled + 1;

  @override
  Future<void> showNow({required String title, required String body, required String payload}) async {
    try {
      await _init();
      await _p.show(id: _nowId, title: title, body: body, notificationDetails: _details, payload: payload);
    } on Object catch (e) {
      debugPrint('notification: $e');
    }
  }

  @override
  Future<bool> allow() async {
    try {
      await _init();
      final ios = _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return await ios.requestPermissions(alert: true, sound: true) ?? false;
      final android = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    } on Object catch (e) {
      debugPrint('notifications: $e');
      return false;
    }
  }

  @override
  Future<void> replaceAll(List<Due> dues) {
    // One at a time: two quick changes must not interleave their cancel and schedule.
    return _queue = _queue.then((_) => _replace(dues)).catchError((Object e) => debugPrint('reminders: $e'));
  }

  Future<void> _replace(List<Due> dues) async {
    await _init();
    await _p.cancelAllPendingNotifications();
    final soonest = [...dues]..sort((a, b) => a.at.compareTo(b.at));
    for (final (i, d) in soonest.take(maxScheduled).indexed) {
      await _p.zonedSchedule(
        id: i,
        title: d.title,
        body: d.body,
        scheduledDate: tz.TZDateTime.from(d.at, tz.local),
        notificationDetails: _details,
        // Within a few minutes is fine for a reminder, and needs no exact-alarm permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: d.daily ? DateTimeComponents.time : null,
      );
    }
  }
}
