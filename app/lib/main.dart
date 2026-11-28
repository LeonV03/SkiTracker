import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import 'config/app_config.dart';
import 'config/app_theme.dart';
import 'data/areas/area_store_platform.dart';
import 'data/areas/areas_repository.dart';
import 'features/areas/areas_controller.dart';
import 'features/home/home_shell.dart';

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
  final areas = AreasController(repository)..load();

  runApp(SkiTrackerApp(config: config, areas: areas));
}

class SkiTrackerApp extends StatelessWidget {
  const SkiTrackerApp({super.key, required this.config, required this.areas, this.home});

  final AppConfig config;
  final AreasController areas;

  /// Replaced in widget tests.
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SkiTracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: home ?? HomeShell(areas: areas),
    );
  }
}
