import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/areas/area_store.dart';
import '../../data/areas/areas_repository.dart';
import '../../tracking/analysis/day_analysis.dart';
import '../../widgets/attribution_bar.dart';
import '../../widgets/format.dart';
import '../map/map_controls.dart';
import '../map/map_legend.dart';
import '../map/trail_geojson.dart';
import '../map/trail_layers.dart';

/// "Jouw dag op de kaart": the whole day as a colored trail. Tap a run in the
/// list to highlight it and zoom to it.
class DayMapScreen extends StatefulWidget {
  const DayMapScreen({
    super.key,
    required this.area,
    required this.repository,
    required this.analysis,
    this.initialRun,
  });

  final InstalledArea area;
  final AreasRepository repository;
  final DayAnalysis analysis;
  final int? initialRun;

  @override
  State<DayMapScreen> createState() => _DayMapScreenState();
}

class _DayMapScreenState extends State<DayMapScreen> {
  late final Future<String> _style = widget.repository.style(widget.area);
  MapLibreMapController? _map;
  bool _ready = false;
  late int? _selected = widget.initialRun;
  double _bearing = 0, _tilt = 0;

  List<Segment> get _runs => widget.analysis.runs.toList();

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    await TrailLayers.add(map);
    _ready = true;
    await _draw();
    await _zoom();
  }

  Future<void> _draw() async {
    final map = _map;
    if (map == null || !_ready) return;
    await TrailLayers.set(map, trailGeoJson(widget.analysis, const [], highlightRun: _selected));
  }

  /// To the selected run, or to the whole day.
  Future<void> _zoom() async {
    final map = _map;
    if (map == null) return;
    final b = _selected == null ? _dayBounds() : runBounds(widget.analysis, _selected!);
    if (b == null) return;
    await map.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(southwest: LatLng(b[1], b[0]), northeast: LatLng(b[3], b[2])),
      left: 40,
      top: 80,
      right: 70,
      bottom: 40,
    ));
  }

  List<double>? _dayBounds() {
    final pts = widget.analysis.points;
    if (pts.isEmpty) return null;
    var w = 180.0, s = 90.0, e = -180.0, n = -90.0;
    for (final p in pts) {
      if (p.lon < w) w = p.lon;
      if (p.lon > e) e = p.lon;
      if (p.lat < s) s = p.lat;
      if (p.lat > n) n = p.lat;
    }
    return [w, s, e, n];
  }

  void _select(int? run) {
    setState(() => _selected = run == _selected ? null : run);
    _draw();
    _zoom();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.area.manifest;
    final runs = _runs;
    return Scaffold(
      appBar: AppBar(title: const Text('Jouw dag op de kaart')),
      body: FutureBuilder<String>(
        future: _style,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('De kaart kon niet laden: ${snapshot.error}'));
          if (!snapshot.hasData) {
            return const ColoredBox(color: AppColors.map, child: Center(child: CircularProgressIndicator()));
          }
          return Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: MapLibreMap(
                        styleString: snapshot.data!,
                        initialCameraPosition: CameraPosition(target: LatLng(m.center[1], m.center[0]), zoom: 12.5),
                        minMaxZoomPreference: const MinMaxZoomPreference(10, 17.5),
                        compassEnabled: false,
                        attributionEnabled: false,
                        trackCameraPosition: true,
                        foregroundLoadColor: AppColors.map,
                        onMapCreated: (c) => _map = c,
                        onStyleLoadedCallback: _onStyleLoaded,
                        onCameraIdle: () {
                          final c = _map?.cameraPosition;
                          if (c == null) return;
                          if ((c.bearing - _bearing).abs() > 0.5 || (c.tilt - _tilt).abs() > 0.5) {
                            setState(() {
                              _bearing = c.bearing;
                              _tilt = c.tilt;
                            });
                          }
                        },
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 16,
                      child: MapButtonColumn(
                        bearing: _bearing,
                        tilt: _tilt,
                        onLegend: () => MapLegend.show(context, showMeetups: false),
                        onNorth: () async {
                          await _map?.animateCamera(CameraUpdate.bearingTo(0));
                          await _map?.animateCamera(CameraUpdate.tiltTo(0));
                          setState(() => _bearing = _tilt = 0);
                        },
                      ),
                    ),
                    Positioned(
                      left: 8,
                      bottom: 8,
                      right: 8,
                      child: Align(alignment: Alignment.bottomLeft, child: AttributionBar(text: m.attribution)),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 200,
                child: runs.isEmpty
                    ? const Center(
                        child: Text('Nog geen runs vandaag.', style: TextStyle(color: AppColors.textSoft)))
                    : ListView.builder(
                        itemCount: runs.length,
                        itemBuilder: (context, i) {
                          final r = runs[i];
                          final piste = r.pistes.isEmpty ? '' : ' · ${r.pistes.first}';
                          return ListTile(
                            selected: _selected == i,
                            selectedTileColor: AppColors.surface2,
                            title: Text('Run ${i + 1}$piste', maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text('${km(r.distanceM)} · ${metres(r.verticalM)} omlaag · ${timeOfDay(r.start)}'),
                            trailing: Text(kmh(r.topSpeedKmh),
                                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text)),
                            onTap: () => _select(i),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
