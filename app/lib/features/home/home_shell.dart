import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../tracking/recorder.dart';
import '../../widgets/app_nav_bar.dart';
import '../areas/areas_controller.dart';
import '../areas/areas_screen.dart';
import '../day/day_screen.dart';
import '../map/map_screen.dart';
import '../map/recording_launcher.dart';

/// Main screen with the bottom menu. Opens on the map when an area is downloaded.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.areas,
    required this.recorder,
    required this.launcher,
    this.mapBuilder,
  });

  final AreasController areas;
  final Recorder recorder;
  final RecordingLauncher launcher;

  /// Replaced in widget tests: the real map needs a platform view.
  final Widget Function(BuildContext context, AreaState area)? mapBuilder;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  AppTab? _tab;
  String? _areaId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.areas,
      builder: (context, _) {
        final ready = widget.areas.areas.where((a) => a.canOpen).toList();
        final tab = _tab ?? (ready.isEmpty ? AppTab.areas : AppTab.map);
        final area = ready.where((a) => a.id == _areaId).firstOrNull ?? ready.firstOrNull;

        return Scaffold(
          body: switch (tab) {
            AppTab.map => area == null
                ? _NoMap(onChoose: () => setState(() => _tab = AppTab.areas))
                : (widget.mapBuilder?.call(context, area) ??
                    MapScreen(
                      area: area.installed!,
                      repository: widget.areas.repository,
                      worksOffline: widget.areas.worksOffline,
                      recorder: widget.recorder,
                      onStartRecording: () => widget.launcher.start(context, area.installed!),
                    )),
            AppTab.day => DayScreen(
                recorder: widget.recorder,
                areaName: (id) => widget.areas.areas.where((a) => a.id == id).firstOrNull?.name,
              ),
            AppTab.group => const _ComingSoon(title: 'Groep', text: 'Hier volg je straks je vrienden en het leaderboard.'),
            AppTab.areas => AreasScreen(
                controller: widget.areas,
                onOpenMap: (id) => setState(() {
                  _areaId = id;
                  _tab = AppTab.map;
                }),
              ),
          },
          bottomNavigationBar: AppNavBar(current: tab, onSelect: (t) => setState(() => _tab = t)),
        );
      },
    );
  }
}

class _NoMap extends StatelessWidget {
  const _NoMap({required this.onChoose});

  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.map_outlined, size: 56, color: AppColors.accent),
              const SizedBox(height: 16),
              Text('Nog geen kaart', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('Download eerst een skigebied. Daarna werkt de kaart zonder bereik.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSoft)),
              const SizedBox(height: 20),
              FilledButton(onPressed: onChoose, child: const Text('Kies een gebied')),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComingSoon extends StatelessWidget {
  const _ComingSoon({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(fontSize: 15, color: AppColors.textSoft)),
          ],
        ),
      ),
    );
  }
}
