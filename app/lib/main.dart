import 'package:material_ui/material_ui.dart';

import 'config/app_config.dart';
import 'config/app_theme.dart';
import 'features/welcome/home_placeholder.dart';

void main() {
  runApp(SkiTrackerApp(config: AppConfig.fromEnvironment()));
}

class SkiTrackerApp extends StatelessWidget {
  const SkiTrackerApp({super.key, required this.config});

  final AppConfig config;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SkiTracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: HomePlaceholder(config: config),
    );
  }
}
