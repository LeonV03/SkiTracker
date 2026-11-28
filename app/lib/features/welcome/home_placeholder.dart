import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../config/app_config.dart';

/// Phase 0 start screen. Replaced by the welcome flow in a later phase.
class HomePlaceholder extends StatelessWidget {
  const HomePlaceholder({super.key, required this.config});

  final AppConfig config;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.downhill_skiing,
                      size: 72, color: AppColors.accent),
                  const SizedBox(height: 16),
                  Text('SkiTracker', style: textTheme.displayMedium),
                  const SizedBox(height: 8),
                  Text(
                    'Je runs en je groep, ook zonder bereik.',
                    style: textTheme.bodyLarge
                        ?.copyWith(color: AppColors.textSoft),
                    textAlign: TextAlign.center,
                  ),
                  if (!config.isProduction) ...[
                    const SizedBox(height: 32),
                    _EnvironmentCard(config: config),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows which backend the build talks to. Hidden in production.
class _EnvironmentCard extends StatelessWidget {
  const _EnvironmentCard({required this.config});

  final AppConfig config;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 110,
                child: Text(label,
                    style: const TextStyle(color: AppColors.textQuiet)),
              ),
              Expanded(
                child: Text(value,
                    style: const TextStyle(color: AppColors.text)),
              ),
            ],
          ),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            row('Omgeving', config.appEnv),
            row('Database',
                config.hasSupabase ? config.supabaseUrl : 'niet ingesteld'),
            row(
                'Gebieden',
                config.areasIndexUrl.isEmpty
                    ? 'niet ingesteld'
                    : config.areasIndexUrl),
            row('GPX-replay', config.enableGpsReplay ? 'aan' : 'uit'),
          ],
        ),
      ),
    );
  }
}
