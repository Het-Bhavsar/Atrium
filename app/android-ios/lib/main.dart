// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

import 'dart:async';

import 'package:atrium/core/app_state.dart';
import 'package:atrium/core/config.dart';
import 'package:atrium/core/routes/app_router.dart';
import 'package:atrium/core/storage/local_store.dart';
import 'package:atrium/core/theme/app_theme.dart';
import 'package:atrium/features/day/data/day_store.dart';
import 'package:atrium/features/day/data/reminder_scheduler.dart';
import 'package:atrium/features/day/data/speech_input.dart';
import 'package:atrium/features/day/presentation/day_widgets.dart';
import 'package:atrium/features/device/presentation/device_sheets.dart';
import 'package:atrium/features/insights/data/device_tier.dart';
import 'package:atrium/features/insights/data/metrics_provider.dart';
import 'package:atrium/features/insights/domain/metrics_snapshot.dart';
import 'package:atrium/features/insights/domain/model_plan.dart';
import 'package:atrium/features/insights/domain/sleep_model.dart';
import 'package:atrium/features/pod/data/pod_api.g.dart';
import 'package:atrium/features/pod/data/pod_session.dart';
import 'package:atrium/features/pod/data/pod_taps.dart';
import 'package:atrium/features/pod/domain/pod.dart';
import 'package:atrium/features/profile/data/profile_store.dart';
import 'package:atrium/features/research/data/raw_recorder.dart';
import 'package:atrium/features/workout/data/workout_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android 14 and older: draw under the system bars, as newer versions always do.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  // Readings and the profile stay on this phone: keep the data folder out of device and cloud backups. Not awaited:
  // nothing on screen depends on it.
  unawaited(_keepOnDevice());
  // The sleep model's training data asks for attribution (ODC-By 1.0); it shows in Settings > Open source.
  LicenseRegistry.addLicense(
    () => Stream.value(
      const LicenseEntryWithLineBreaks(
        ['Sleep model training data'],
        'The sleep and wake model (sleep_v1) was trained on the sleep-accel dataset 1.0.0, used under the Open Data Commons Attribution License (ODC-By) 1.0.',
      ),
    ),
  );
  // Everything the first frame needs, read in parallel: the profile, and on real builds the sleep model (data: a
  // retrained file ships without a code change), this phone's tier for the model plan and the metrics saved last
  // time, so Today opens with numbers while the log is read and recomputed off the UI isolate.
  final storeF = ProfileStore.open();
  final modelsF = kRealData ? rootBundle.loadString(SleepModels.asset).then(SleepModels.parse) : Future<SleepModels?>.value();
  final tierF = kRealData ? probeDeviceTier() : Future.value(DeviceTier.mid);
  final cacheF = kRealData ? MetricsCache.load() : Future<MetricsSnapshot?>.value();
  // Opening the profile store opens the Hive boxes (settings, profile, metrics: `local_store.dart`).
  final store = await storeF;
  final saved = await store.load();
  final settings = LocalStore.box(LocalStore.settings);
  // Someone who finished onboarding opens on Today, not the welcome pages.
  final onboarded = (settings?.get('app') as Map<Object?, Object?>?)?['onboarded'] == true;
  runApp(
    ProviderScope(
      overrides: [
        settingsBoxProvider.overrideWithValue(settings),
        startRouteProvider.overrideWithValue(onboarded && !const bool.hasEnvironment('ATRIUM_START') ? '/today' : kStartRoute),
        profileStoreProvider.overrideWithValue(store),
        savedProfileProvider.overrideWithValue(saved),
        reminderSchedulerProvider.overrideWithValue(PhoneReminders()),
        speechInputProvider.overrideWithValue(PhoneSpeech()),
        sleepModelsProvider.overrideWithValue(await modelsF),
        deviceTierProvider.overrideWithValue(await tierF),
        metricsCacheProvider.overrideWithValue(await cacheF),
      ],
      child: const AtriumApp(),
    ),
  );
}

/// The first screen: Today once onboarding is done, else `kStartRoute`.
final startRouteProvider = Provider<String>((ref) => kStartRoute);

Future<void> _keepOnDevice() async {
  try {
    await FilesHostApi().keepOnDevice((await getApplicationSupportDirectory()).path);
  } on Object catch (e) {
    debugPrint('keepOnDevice: $e');
  }
}

class AtriumApp extends ConsumerStatefulWidget {
  const AtriumApp({super.key});

  @override
  ConsumerState<AtriumApp> createState() => _AtriumAppState();
}

class _AtriumAppState extends ConsumerState<AtriumApp> {
  late final GoRouter _router = buildRouter(initial: ref.read(startRouteProvider), onQuery: kDebugMode ? _applyQuery : null);

  /// Debug builds: the HTML prototype's URL switches (build, dev, data, glasses, labs, sheet), so each screen
  /// and state can be opened by deep link for side-by-side checks.
  void _applyQuery(Map<String, String> q) {
    const dev = {
      'worn': PodSituation.worn,
      'offskin': PodSituation.offSkin,
      'charging': PodSituation.charging,
      'full': PodSituation.full,
      'cold': PodSituation.cold,
      'syncdue': PodSituation.syncDue,
      'notfound': PodSituation.notFound,
    };
    Future.microtask(() {
      ref
          .read(appStateProvider.notifier)
          .update(
            (s) => s.copyWith(
              // Like the prototype URL, a key left out means its default.
              build: q['build'] == 'evt' ? Build.evt : Build.v1,
              situation: dev[q['dev']] ?? PodSituation.worn,
              // Real-data builds work the data state out from the log; only an explicit key overrides it.
              data: DataState.values.asNameMap()[q['data']] ?? (kRealData ? s.data : DataState.normal),
              glasses: q['glasses'] == null ? null : q['glasses'] == 'yes',
              labs: q['labs'] == '1',
            ),
          );
      final tap = int.tryParse(q['tap'] ?? '');
      if (tap != null) ref.read(podTapProvider.notifier).seen(PodTap(sequence: ++_debugTaps, count: tap, time: 0));
      final y = double.tryParse(q['y'] ?? '');
      if (y != null) {
        // Scroll every vertical list on screen to y (debug capture of long pages).
        WidgetsBinding.instance.addPostFrameCallback((_) {
          void visit(Element e) {
            if (e is StatefulElement && e.state is ScrollableState) {
              final p = (e.state as ScrollableState).position;
              if (p.axis == Axis.vertical && p.hasContentDimensions) p.jumpTo(y.clamp(p.minScrollExtent, p.maxScrollExtent));
            }
            e.visitChildElements(visit);
          }

          _router.routerDelegate.navigatorKey.currentContext?.visitChildElements(visit);
        });
      }
      final sheet = q['sheet'];
      if (sheet == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _router.routerDelegate.navigatorKey.currentContext;
        if (ctx == null) return;
        if (sheet == 'box') showBoxContents(ctx);
        if (sheet == 'plinth-info') showPlinthInfo(ctx);
      });
    });
  }

  int _debugTaps = 0;
  StreamSubscription<String>? _opened;

  /// Two taps on the pod: tell Atrium something. Three: start a workout. With the app closed or behind another, the
  /// phone shows a notification that does it, since neither phone lets an app open itself.
  void _onTap(PodTap t) {
    final life = WidgetsBinding.instance.lifecycleState;
    if (life == null || life == AppLifecycleState.resumed) {
      _act(t.count == 3 ? 'workout' : 'tell');
      return;
    }
    final phone = ref.read(reminderSchedulerProvider);
    unawaited(
      t.count == 3
          ? phone?.showNow(title: 'Start a workout?', body: 'You tapped your pod three times.', payload: 'workout')
          : phone?.showNow(title: 'Tell Atrium', body: 'You tapped your pod twice. Open to speak or type.', payload: 'tell'),
    );
  }

  void _act(String what) {
    // Not over the welcome pages.
    final onTab = const {'today', 'trends', 'device', 'settings'}.contains(_router.state.uri.pathSegments.firstOrNull);
    final ctx = _router.routerDelegate.navigatorKey.currentContext;
    if (!onTab || ctx == null) return;
    if (what == 'workout') {
      ref.read(workoutProvider.notifier).start('Workout');
      if (!_router.state.uri.path.endsWith('/workout')) ctx.pushDetail('/workout');
    } else if (what == 'tell') {
      unawaited(showTellSheet(ctx, ref, listen: true));
    }
  }

  @override
  void dispose() {
    unawaited(_opened?.cancel());
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    ref.listenManual(podTapProvider, (_, t) {
      if (t != null) _onTap(t);
    });
    // After a frame (it asks for one), so a notification that started the app finds its first page.
    _opened = ref.read(reminderSchedulerProvider)?.opened.listen((p) => WidgetsBinding.instance.endOfFrame.then((_) => _act(p)));
    // Real builds: reconnect to the bonded pod and start syncing as soon as the app opens.
    if (kRealData) ref.read(podSessionProvider);
    // Raw signal recording, when it is on: records on every connect (demo: from a synthetic signal while open).
    ref.read(rawRecorderProvider);
    // The day log schedules its reminders again on each launch (a new time zone, a phone restore).
    ref.read(dayLogProvider);
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(appStateProvider.select((s) => s.themeMode));
    return MaterialApp.router(
      title: 'Atrium',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: mode,
      routerConfig: _router,
      // Status bar icons follow the theme; photo pages override this with a light style.
      builder: (context, child) =>
          AnnotatedRegion<SystemUiOverlayStyle>(value: Theme.of(context).brightness == Brightness.dark ? kLightBars : kDarkBars, child: child!),
    );
  }
}
