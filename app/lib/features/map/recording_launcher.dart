import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../config/app_colors.dart';
import '../../config/app_config.dart';
import '../../data/areas/area_store.dart';
import '../../data/areas/areas_repository.dart';
import '../../tracking/analysis/gpx.dart';
import '../../tracking/location/geolocator_source.dart';
import '../../tracking/location/location_source.dart';
import '../../tracking/location/replay_source.dart';
import '../../tracking/device/device.dart';
import '../../tracking/recorder.dart';

/// Starts or resumes a recording: picks the source, asks for permissions.
class RecordingLauncher {
  RecordingLauncher({
    required this.recorder,
    required this.repository,
    required this.config,
    http.Client? client,
    Device? device,
  })  : _client = client ?? repository.client,
        _device = device ?? platformDevice();

  final Recorder recorder;
  final AreasRepository repository;
  final AppConfig config;
  final http.Client _client;
  final Device _device;

  static const testDay = 'flachau-testdag.gpx';

  /// [testRide]: real GPS, but all distance counts (walking, cycling, by car).
  Future<void> start(BuildContext context, InstalledArea area, {bool testRide = false}) async {
    final source = testRide
        ? (await _ensurePermissions(context) ? GeolocatorLocationSource() : null)
        : await _chooseSource(context);
    if (source == null || !context.mounted) return;
    final geo = await repository.geo(area);
    if (recorder.state == RecorderState.paused && recorder.areaId == area.id) {
      await recorder.resume(source);
    } else {
      await recorder.start(areaId: area.id, geo: geo, source: source, testRide: testRide);
    }
  }

  Future<LocationSource?> _chooseSource(BuildContext context) async {
    var choice = _Choice.gps;
    var speed = 20.0;
    if (config.enableGpsReplay) {
      final picked = await showModalBottomSheet<(_Choice, double)>(
        context: context,
        builder: (context) => _SourceSheet(),
      );
      if (picked == null) return null;
      (choice, speed) = picked;
    }
    if (!context.mounted) return null;
    if (choice == _Choice.replay) return _replay(context, speed);
    return await _ensurePermissions(context) ? GeolocatorLocationSource() : null;
  }

  /// Testdag from area-builder/serve.py (next to areas.json), not bundled in the app.
  Future<LocationSource?> _replay(BuildContext context, double speed) async {
    final index = config.areasIndexUri;
    if (index == null) {
      _say(context, 'Geen AREAS_INDEX_URL ingesteld: kan de testdag niet ophalen.');
      return null;
    }
    try {
      final response = await _client.get(index.resolve('testdata/$testDay'));
      if (response.statusCode != 200) throw Exception('HTTP ${response.statusCode}');
      final track = parseGpx(response.body);
      return ReplayLocationSource(track, speed: speed);
    } catch (e) {
      if (context.mounted) _say(context, 'Testdag niet gevonden ($e). Draait serve.py?');
      return null;
    }
  }

  Future<bool> _ensurePermissions(BuildContext context) async {
    final result = await GeolocatorLocationSource.ensurePermission();
    if (!context.mounted) return false;
    switch (result) {
      case LocationPermissionResult.serviceOff:
        _say(context, 'Zet locatie aan in de instellingen van je telefoon.');
        return false;
      case LocationPermissionResult.denied:
        _say(context, 'Zonder locatie kan SkiTracker niet opnemen.');
        return false;
      case LocationPermissionResult.deniedForever:
        _say(context, 'Locatie staat uit voor SkiTracker. Zet het aan bij Instellingen › Apps.');
        await openAppSettings();
        return false;
      case LocationPermissionResult.granted:
        break;
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;

    // The live recording notification (RecordingService.kt) needs permission on Android 13+.
    await Permission.notification.request();
    if (!context.mounted) return true;
    if (!await Permission.ignoreBatteryOptimizations.isGranted && context.mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Opname laten doorlopen'),
          content: const Text('Sta toe dat SkiTracker niet wordt stilgelegd door accu-optimalisatie, '
              'anders stopt Android de opname als je scherm uit staat.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Later')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Toestaan')),
          ],
        ),
      );
      if (ok == true) await Permission.ignoreBatteryOptimizations.request();
    }
    if (context.mounted) await warnPowerSave(context);
    return true;
  }

  /// Battery saver often stops the GPS while the screen is off, and Android has
  /// no per-app exception. Asked at every start, so it is not forgotten. The
  /// recording starts either way. Turned on later, RecordingService.kt warns.
  Future<void> warnPowerSave(BuildContext context) async {
    if (!await _device.isPowerSaveOn() || !context.mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Spaarstand staat aan'),
        content: const Text('Je GPS kan stoppen als je scherm uit gaat. Dan mist je opname stukken van je dag.\n\n'
            'Zet de spaarstand uit voor een goede opname. SkiTracker is zelf al zuinig: '
            'in de lift en bij stilstand meet de GPS minder vaak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Toch starten')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Spaarstand uitzetten')),
        ],
      ),
    );
    if (open == true) await _device.openPowerSaveSettings();
  }

  void _say(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

enum _Choice { gps, replay }

class _SourceSheet extends StatefulWidget {
  @override
  State<_SourceSheet> createState() => _SourceSheetState();
}

class _SourceSheetState extends State<_SourceSheet> {
  double _speed = 20;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Opname starten', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, (_Choice.gps, 1.0)),
              icon: const Icon(Icons.gps_fixed),
              label: const Text('Echte GPS'),
            ),
            const SizedBox(height: 20),
            const Text('Testmodus: speel de nep-skidag af als GPS',
                style: TextStyle(color: AppColors.textSoft)),
            const SizedBox(height: 8),
            SegmentedButton<double>(
              segments: const [
                ButtonSegment(value: 1, label: Text('1x')),
                ButtonSegment(value: 5, label: Text('5x')),
                ButtonSegment(value: 20, label: Text('20x')),
              ],
              selected: {_speed},
              onSelectionChanged: (s) => setState(() => _speed = s.first),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(context, (_Choice.replay, _speed)),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Speel GPX af'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          ],
        ),
      ),
    );
  }
}
