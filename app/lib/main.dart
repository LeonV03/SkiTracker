import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import 'config/app_config.dart';
import 'config/app_theme.dart';
import 'data/areas/area_store_platform.dart';
import 'data/areas/areas_repository.dart';
import 'data/local/database.dart';
import 'data/local/dev_options.dart';
import 'data/local/settings_store.dart';
import 'data/remote/supabase_backend.dart';
import 'features/areas/areas_controller.dart';
import 'features/group/group_controller.dart';
import 'features/group/live_services.dart';
import 'features/home/home_shell.dart';
import 'features/map/recording_launcher.dart';
import 'features/map/recording_notification.dart';
import 'tracking/analysis/area_geo.dart';
import 'tracking/device/battery_watch.dart';
import 'tracking/device/device.dart';
import 'tracking/location/geolocator_source.dart';
import 'tracking/notification/recording_notifier.dart';
import 'tracking/recorder.dart';
import 'tracking/sensors/sensors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();

  if (kIsWeb) {
    // web/index.html loads MapLibre GL JS itself and registers pmtiles://.
    MapLibreMap.webLibrarySource = const MapLibreJsSource.preloaded();
  }

  final client = http.Client();
  final repository = AreasRepository(
    store: await createAreaStore(client),
    client: client,
    indexUrl: config.areasIndexUri,
  );
  final areas = AreasController(repository);
  final db = AppDatabase();
  final recorder = Recorder(
    db: db,
    barometer: kIsWeb ? null : BarometerAltitude(),
    motion: kIsWeb ? null : MotionWatcher(),
  );
  final device = platformDevice();
  final launcher = RecordingLauncher(recorder: recorder, repository: repository, config: config, device: device);
  final battery = BatteryWatch(recorder: recorder, device: device)..start();
  // The live notification; on Android it also keeps the recording going when
  // the app is swiped away (MainActivity.kt keeps one engine for the process).
  RecordingNotificationController(
    recorder: recorder,
    notifier: platformRecordingNotifier(),
    resumeSource: GeolocatorLocationSource.new,
  ).start();
  final settings = PrefsSettingsStore();
  // Starting the client needs no connection; signing in waits until there is one.
  final backend = config.hasSupabase
      ? await SupabaseGroupBackend.initialize(url: config.supabaseUrl, publishableKey: config.supabasePublishableKey)
      : null;
  final group = GroupController(settings: settings, backend: backend, inviteUrl: config.inviteUrl);
  final live = LiveServices(db: db, settings: settings, group: group, recorder: recorder, backend: backend);
  final dev = DevOptions(settings: settings, device: device);

  runApp(SkiTrackerApp(
    config: config,
    areas: areas,
    recorder: recorder,
    launcher: launcher,
    group: group,
    live: live,
    dev: dev,
    battery: battery,
  ));

  unawaited(dev.load());
  await group.load();
  flushWhenSignedIn(group, live);
  unawaited(group.sync());
  await areas.load();
  Future<AreaGeo?> geoFor(String areaId) async {
    final installed = areas.areas.where((a) => a.id == areaId && a.installed != null).firstOrNull;
    return installed == null ? null : repository.geo(installed.installed!);
  }

  // A recording left open (app killed, crash, phone restarted) of today goes
  // on by itself; an older one comes back paused. Otherwise the day screen
  // shows the last recording.
  if (await recorder.restoreOpen(geoFor)) {
    if (!kIsWeb && recorder.canAutoResume() && await GeolocatorLocationSource.hasPermission()) {
      await recorder.resume(GeolocatorLocationSource());
    }
  } else {
    await recorder.showLatest(geoFor);
  }

  // New analysis rules: work out the stored days again, once. The group gets
  // the changed runs through the outbox.
  const key = 'analysis_version';
  if (await settings.readCache(key) != '${Recorder.analysisVersion}') {
    await recorder.reanalyseStored(geoFor);
    await settings.writeCache(key, '${Recorder.analysisVersion}');
  }
}

class SkiTrackerApp extends StatelessWidget {
  const SkiTrackerApp({
    super.key,
    required this.config,
    required this.areas,
    required this.recorder,
    required this.launcher,
    required this.group,
    this.live,
    this.home,
    this.dev,
    this.battery,
  });

  final DevOptions? dev;
  final BatteryWatch? battery;

  /// Sharing with the group; null in widget tests that do not need it.
  final LiveServices? live;

  final AppConfig config;
  final AreasController areas;
  final Recorder recorder;
  final RecordingLauncher launcher;
  final GroupController group;

  /// Replaced in widget tests.
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SkiTracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: home ?? HomeShell(
            areas: areas,
            recorder: recorder,
            launcher: launcher,
            group: group,
            friends: live?.friends,
            leaderboard: live?.leaderboard,
            meetups: live?.meetups,
            onSync: live?.sync,
            dev: dev,
            battery: battery,
          ),
    );
  }
}
