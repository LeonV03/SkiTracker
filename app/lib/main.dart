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
import 'data/local/settings_store.dart';
import 'data/remote/supabase_backend.dart';
import 'features/areas/areas_controller.dart';
import 'features/group/group_controller.dart';
import 'features/home/home_shell.dart';
import 'features/map/recording_launcher.dart';
import 'tracking/analysis/area_geo.dart';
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
  final recorder = Recorder(
    db: AppDatabase(),
    barometer: kIsWeb ? null : BarometerAltitude(),
    motion: kIsWeb ? null : MotionWatcher(),
  );
  final launcher = RecordingLauncher(recorder: recorder, repository: repository, config: config);
  final group = GroupController(
    settings: PrefsSettingsStore(),
    // Starting the client needs no connection; signing in waits until there is one.
    backend: config.hasSupabase
        ? await SupabaseGroupBackend.initialize(
            url: config.supabaseUrl, publishableKey: config.supabasePublishableKey)
        : null,
    inviteUrl: config.inviteUrl,
  );

  runApp(SkiTrackerApp(config: config, areas: areas, recorder: recorder, launcher: launcher, group: group));

  await group.load();
  unawaited(group.sync());
  await areas.load();
  Future<AreaGeo?> geoFor(String areaId) async {
    final installed = areas.areas.where((a) => a.id == areaId && a.installed != null).firstOrNull;
    return installed == null ? null : repository.geo(installed.installed!);
  }

  // A recording left open (app killed during the day) comes back paused;
  // otherwise the day screen shows the last recording.
  if (!await recorder.restoreOpen(geoFor)) await recorder.showLatest(geoFor);
}

class SkiTrackerApp extends StatelessWidget {
  const SkiTrackerApp({
    super.key,
    required this.config,
    required this.areas,
    required this.recorder,
    required this.launcher,
    required this.group,
    this.home,
  });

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
      home: home ?? HomeShell(areas: areas, recorder: recorder, launcher: launcher, group: group),
    );
  }
}
