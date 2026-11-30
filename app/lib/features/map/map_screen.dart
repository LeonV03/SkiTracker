import 'dart:async';
import 'dart:math' show Point, max;

import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/areas/area_store.dart';
import '../../data/areas/areas_repository.dart';
import '../../tracking/recorder.dart';
import '../../widgets/attribution_bar.dart';
import '../group/friends_controller.dart';
import 'live_panel.dart';

/// Live map of one downloaded area: basemap, hillshade, pistes, lifts, huts,
/// your position and trail, and the live panel underneath.
class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.area,
    required this.repository,
    required this.worksOffline,
    required this.recorder,
    required this.onStartRecording,
    this.friends,
  });

  final InstalledArea area;
  final AreasRepository repository;
  final bool worksOffline;
  final Recorder recorder;
  final VoidCallback onStartRecording;

  /// Friends of the active group. Realtime is open only while this screen is.
  final FriendsController? friends;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late Future<String> _style;
  MapLibreMapController? _map;
  bool _hillshade = true;
  bool _styleReady = false;
  bool _follow = true;
  Timer? _throttle;
  int _drawnPoints = -1;

  static const _empty = {'type': 'FeatureCollection', 'features': <Object>[]};

  @override
  void initState() {
    super.initState();
    _style = widget.repository.style(widget.area);
    widget.recorder.addListener(_onRecorder);
    widget.friends?.addListener(_onFriends);
    widget.friends?.setMapVisible(true);
    // Re-fade friends whose position gets old while you look at the map.
    _friendsClock = Timer.periodic(const Duration(minutes: 1), (_) => _drawFriends());
  }

  @override
  void dispose() {
    widget.recorder.removeListener(_onRecorder);
    widget.friends?.removeListener(_onFriends);
    widget.friends?.setMapVisible(false);
    _throttle?.cancel();
    _friendsThrottle?.cancel();
    _friendsClock?.cancel();
    super.dispose();
  }

  Timer? _friendsThrottle;
  Timer? _friendsClock;

  void _onFriends() {
    if (_friendsThrottle?.isActive ?? false) return;
    _friendsThrottle = Timer(const Duration(milliseconds: 500), _drawFriends);
  }

  /// Friends as colored dots with their name; old positions are faded.
  Future<void> _drawFriends() async {
    final map = _map;
    final friends = widget.friends;
    if (map == null || !_styleReady || friends == null) return;
    final now = DateTime.now();
    await map.setGeoJsonSource('friends', {
      'type': 'FeatureCollection',
      'features': [
        for (final f in friends.friends)
          if (f.hasPosition)
            {
              'type': 'Feature',
              'properties': {
                'name': f.name,
                'color': f.color,
                'opacity': f.isStale(now) ? 0.45 : 1.0,
              },
              'geometry': {
                'type': 'Point',
                'coordinates': [f.lon, f.lat],
              },
            },
      ],
    });
  }

  /// Your own position: a dot plus the trail of this recording.
  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    await map.addGeoJsonSource('trail', _empty);
    await map.addGeoJsonSource('friends', _empty);
    await map.addGeoJsonSource('me', _empty);
    await map.addLineLayer(
      'trail',
      'trail-line',
      const LineLayerProperties(
        lineColor: '#0284C7',
        lineWidth: 3,
        lineOpacity: 0.55,
        lineJoin: 'round',
        lineCap: 'round',
      ),
    );
    await map.addCircleLayer(
      'friends',
      'friends-dot',
      const CircleLayerProperties(
        circleRadius: 8,
        circleColor: ['get', 'color'],
        circleOpacity: ['get', 'opacity'],
        circleStrokeColor: '#0A1A2F',
        circleStrokeWidth: 2.5,
        circleStrokeOpacity: ['get', 'opacity'],
      ),
    );
    await map.addSymbolLayer(
      'friends',
      'friends-name',
      const SymbolLayerProperties(
        textField: ['get', 'name'],
        textFont: ['Noto Sans Medium'],
        textSize: 13,
        textOffset: [0, 1.3],
        textAnchor: 'top',
        textColor: '#0A1A2F',
        textHaloColor: '#FFFFFF',
        textHaloWidth: 1.6,
        textOpacity: ['get', 'opacity'],
        textAllowOverlap: true,
      ),
    );
    await map.addCircleLayer(
      'me',
      'me-halo',
      const CircleLayerProperties(
        circleRadius: 22,
        circleColor: '#0284C7',
        circleOpacity: 0.18,
      ),
    );
    await map.addCircleLayer(
      'me',
      'me-dot',
      const CircleLayerProperties(
        circleRadius: 9,
        circleColor: '#0284C7',
        circleStrokeColor: '#FFFFFF',
        circleStrokeWidth: 3,
      ),
    );
    _styleReady = true;
    _drawnPoints = -1;
    await _drawPosition();
    await _drawFriends();
  }

  /// At most one redraw per second: the map does not need every fix.
  void _onRecorder() {
    if (_throttle?.isActive ?? false) return;
    _throttle = Timer(const Duration(seconds: 1), _drawPosition);
  }

  Future<void> _drawPosition() async {
    final map = _map;
    final pts = widget.recorder.points;
    if (map == null || !_styleReady || pts.length == _drawnPoints) return;
    _drawnPoints = pts.length;
    if (pts.isEmpty) {
      await map.setGeoJsonSource('me', _empty);
      await map.setGeoJsonSource('trail', _empty);
      return;
    }
    final last = pts.last;
    // Keep the trail light: at most ~1500 vertices.
    final step = max(1, pts.length ~/ 1500);
    final line = [
      for (var i = 0; i < pts.length; i += step) [pts[i].lon, pts[i].lat],
      [last.lon, last.lat],
    ];
    await map.setGeoJsonSource('trail', {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': <String, Object>{},
          'geometry': {'type': 'LineString', 'coordinates': line},
        },
      ],
    });
    await map.setGeoJsonSource('me', {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': <String, Object>{},
          'geometry': {
            'type': 'Point',
            'coordinates': [last.lon, last.lat],
          },
        },
      ],
    });
    if (_follow && widget.recorder.state == RecorderState.recording) {
      await map.animateCamera(
        CameraUpdate.newLatLng(LatLng(last.lat, last.lon)),
        duration: const Duration(milliseconds: 600),
      );
    }
  }

  void _centerOnMe() {
    final last = widget.recorder.lastPoint;
    setState(() => _follow = true);
    if (last == null) return;
    _map?.animateCamera(
      CameraUpdate.newLatLngZoom(LatLng(last.lat, last.lon), 14.5),
    );
  }

  @override
  void didUpdateWidget(MapScreen old) {
    super.didUpdateWidget(old);
    if (old.area.folderName != widget.area.folderName) {
      _style = widget.repository.style(widget.area);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.area.manifest;
    return FutureBuilder<String>(
      future: _style,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _Message('De kaart kon niet laden: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const ColoredBox(
            color: AppColors.map,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: MapLibreMap(
                      key: ValueKey(widget.area.folderName),
                      styleString: snapshot.data!,
                      initialCameraPosition: CameraPosition(
                        target: LatLng(m.center[1], m.center[0]),
                        zoom: 12.5,
                      ),
                      cameraTargetBounds: CameraTargetBounds(
                        LatLngBounds(
                          southwest: LatLng(m.bbox[1] - 0.02, m.bbox[0] - 0.03),
                          northeast: LatLng(m.bbox[3] + 0.02, m.bbox[2] + 0.03),
                        ),
                      ),
                      minMaxZoomPreference: const MinMaxZoomPreference(
                        10,
                        17.5,
                      ),
                      tiltGesturesEnabled: true,
                      compassEnabled: true,
                      compassViewPosition: CompassViewPosition.topRight,
                      compassViewMargins: const Point(16, 110),
                      // Our own AttributionBar is always visible instead.
                      attributionEnabled: false,
                      foregroundLoadColor: AppColors.map,
                      onMapCreated: (c) => _map = c,
                      onStyleLoadedCallback: _onStyleLoaded,
                      // Panning by hand stops following your position until you tap the button.
                      onCameraMoveStarted: (reason) {
                        if (reason == CameraMoveReason.gesture &&
                            _follow &&
                            widget.recorder.state == RecorderState.recording) {
                          setState(() => _follow = false);
                        }
                      },
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: _StatusPill(
                                  name: m.name,
                                  offline: widget.worksOffline,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            _MapButton(
                              icon: Icons.layers_outlined,
                              label: 'Kaartlagen',
                              onPressed: _showLayers,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    bottom: 8,
                    right: 72,
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: AttributionBar(text: m.attribution),
                    ),
                  ),
                  if (widget.recorder.lastPoint != null)
                    Positioned(
                      right: 16,
                      bottom: 16,
                      child: SizedBox.square(
                        dimension: 52,
                        child: IconButton(
                          onPressed: _centerOnMe,
                          tooltip: 'Centreer op mij',
                          icon: Icon(
                            _follow
                                ? Icons.my_location
                                : Icons.location_searching,
                            size: 22,
                          ),
                          color: AppColors.accent,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.background,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            LivePanel(
              recorder: widget.recorder,
              onStart: widget.onStartRecording,
            ),
          ],
        );
      },
    );
  }

  void _showLayers() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
            child: SwitchListTile(
              title: const Text('Reliëf'),
              subtitle: const Text('Schaduw van de bergen'),
              value: _hillshade,
              onChanged: (v) {
                setSheet(() => _hillshade = v);
                setState(() {});
                _map?.setLayerVisibility('hillshade', v);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.name, required this.offline});

  final String name;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: offline ? AppColors.good : const Color(0xFFFACC15),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '${offline ? 'Offline' : 'Online test'} · $name',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 44,
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        icon: Icon(icon, size: 20),
        color: AppColors.text,
        style: IconButton.styleFrom(backgroundColor: AppColors.background),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}
