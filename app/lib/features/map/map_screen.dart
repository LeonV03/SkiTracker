import 'dart:async';
import 'dart:math' show Point, pow, sqrt;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;

import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/areas/area_store.dart';
import '../../data/areas/areas_repository.dart';
import '../../data/remote/live_models.dart';
import '../../tracking/analysis/area_geo.dart';
import '../../tracking/device/battery_watch.dart';
import '../../tracking/recorder.dart';
import '../../widgets/attribution_bar.dart';
import 'emergency_sheet.dart';
import '../group/friends_controller.dart';
import 'friend_sheet.dart';
import '../group/meetups_controller.dart';
import 'live_panel.dart';
import 'map_controls.dart';
import 'map_legend.dart';
import 'map_pin.dart';
import 'meetup_sheet.dart';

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
    this.onStartTestRide,
    this.friends,
    this.meetups,
    this.battery,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final MeetupsController? meetups;

  /// Battery level and estimate in the live panel; null when unknown.
  final BatteryWatch? battery;
  final DateTime Function() now;

  final InstalledArea area;
  final AreasRepository repository;
  final bool worksOffline;
  final Recorder recorder;
  final VoidCallback onStartRecording;
  final VoidCallback? onStartTestRide;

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

  /// Camera rotation and tilt, for our own compass button.
  double _bearing = 0;
  double _tilt = 0;

  static const _empty = {'type': 'FeatureCollection', 'features': <Object>[]};
  static const _startZoom = 12.5;

  @override
  void initState() {
    super.initState();
    _style = widget.repository.style(widget.area);
    widget.recorder.addListener(_onRecorder);
    widget.friends?.addListener(_onFriends);
    widget.friends?.setMapVisible(true);
    widget.meetups?.addListener(_onMeetups);
    widget.meetups?.setMapVisible(true);
    // Re-fade friends whose position gets old while you look at the map.
    _friendsClock = Timer.periodic(const Duration(minutes: 1), (_) => _drawFriends());
  }

  void _onMeetups() {
    setState(() {});
    unawaited(_drawMeetups());
  }

  /// Meetups as red pins with "12:30 · place".
  Future<void> _drawMeetups() async {
    final map = _map;
    final c = widget.meetups;
    if (map == null || !_styleReady || c == null) return;
    final now = widget.now();
    await map.setGeoJsonSource('meetups', {
      'type': 'FeatureCollection',
      'features': [
        for (final m in c.meetups)
          {
            'type': 'Feature',
            'properties': {
              'label': [
                '${meetupWhen(m.meetAt, now).replaceFirst('Vandaag ', '')} · ${m.place}',
                if (c.seenList(m).length > 1) seenCount(c.seenList(m)),
              ].join('\n'),
            },
            'geometry': {
              'type': 'Point',
              'coordinates': [m.lon, m.lat],
            },
          },
      ],
    });
  }

  bool _picking = false;
  late final Future<AreaGeo> _geo = widget.repository.geo(widget.area);

  void _startPicking() {
    final c = widget.meetups;
    if (c == null) return;
    if (!c.canCreate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Word eerst lid van een groep (tabblad Groep) om af te spreken.')),
      );
      return;
    }
    setState(() {
      _picking = !_picking;
      // Do not pull the map back to your position while you place the pin.
      if (_picking) _follow = false;
    });
  }

  /// While placing a pin, a tap on the map moves the pin there. Otherwise a
  /// tap on a hut shows its name and how far it is from the piste.
  Future<void> _onMapClick(Point<double> point, LatLng at) async {
    if (!_picking) {
      if (await _showFriendAt(point, at)) return;
      await _showHutAt(point);
      return;
    }
    _follow = false;
    await _map?.animateCamera(CameraUpdate.newLatLng(at), duration: const Duration(milliseconds: 300));
  }

  /// A tap on a friend's dot: name, status and when it was last updated.
  Future<bool> _showFriendAt(Point<double> point, LatLng at) async {
    final friends = widget.friends;
    final map = _map;
    if (friends == null || map == null) return false;
    final withPosition = friends.friends.where((f) => f.hasPosition).toList();
    if (withPosition.isEmpty) return false;
    Friend? f;
    try {
      // Compare on the screen: exact whatever the zoom, tilt or rotation.
      // The map reports physical pixels on Android, logical ones elsewhere.
      final scale = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? MediaQuery.devicePixelRatioOf(context)
          : 1.0;
      final spots = await map.toScreenLocationBatch([for (final x in withPosition) LatLng(x.lat!, x.lon!)]);
      var best = 32.0 * scale;
      for (final (i, s) in spots.indexed) {
        final d = sqrt(pow(s.x - point.x, 2) + pow(s.y - point.y, 2));
        if (d <= best) {
          best = d.toDouble();
          f = withPosition[i];
        }
      }
    } catch (_) {
      // Not supported here: by distance at the current zoom.
      f = friendAt(withPosition, at.latitude, at.longitude, map.cameraPosition?.zoom ?? _startZoom);
    }
    final tapped = f;
    if (tapped == null || !mounted) return false;
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => FriendSheet(friend: tapped, now: DateTime.now()),
    );
    return true;
  }

  Future<void> _showHutAt(Point<double> point) async {
    final map = _map;
    if (map == null) return;
    List<dynamic> hits;
    try {
      final box = Rect.fromCenter(center: Offset(point.x, point.y), width: 36, height: 36);
      hits = await map.queryRenderedFeaturesInRect(box, ['huts', 'hut-labels'], null);
    } catch (_) {
      return; // not supported here (e.g. some web builds)
    }
    if (hits.isEmpty || !mounted) return;
    final props = (hits.first as Map)['properties'] as Map? ?? const {};
    final name = props['name'] as String?;
    if (name == null || name.isEmpty) return;
    final d = props['distance_to_piste_m'];
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(d is num ? '$name · ${d.round()} m van de piste' : name),
        duration: const Duration(seconds: 4),
      ));
  }

  /// "Pin hier zetten": the pin stands in the middle of the map.
  Future<void> _confirmPin() async {
    final at = _map?.cameraPosition?.target;
    setState(() => _picking = false);
    if (at != null) await _placePin(at);
  }

  /// Long press: put a pin straight away (phones; the button works everywhere).
  Future<void> _onMapLongClick(Point<double> _, LatLng at) async {
    final c = widget.meetups;
    if (c == null || !c.canCreate) {
      _startPicking(); // explains that a group is needed
      return;
    }
    setState(() => _picking = false);
    await _placePin(at);
  }

  /// Shows a pin where you tapped, then asks for the time and place name.
  Future<void> _placePin(LatLng at) async {
    final c = widget.meetups;
    final map = _map;
    if (c == null) return;
    await map?.setGeoJsonSource('meetup-draft', {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': {'label': 'Nieuwe pin'},
          'geometry': {
            'type': 'Point',
            'coordinates': [at.longitude, at.latitude],
          },
        },
      ],
    });
    String? place;
    try {
      place = (await _geo).nearestHut(at.longitude, at.latitude, maxM: 150)?.name;
    } catch (_) {
      // No hut names: the field stays empty.
    }
    if (!mounted) return;
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => NewMeetupSheet(
        controller: c,
        lat: at.latitude,
        lon: at.longitude,
        suggestedPlace: place,
        now: widget.now,
      ),
    );
    // Saved (then it is a real pin) or cancelled: the draft pin goes.
    await _map?.setGeoJsonSource('meetup-draft', _empty);
  }

  void _showMeetup(Meetup m) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MeetupDetailsSheet(
        meetup: m,
        now: widget.now(),
        seen: widget.meetups?.seenList(m) ?? const [],
        onSeen: widget.meetups?.unseen.any((u) => u.id == m.id) ?? false
            ? () => widget.meetups?.markSeen(m.id)
            : null,
        onShow: () => _map?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(m.lat, m.lon), 15)),
        onRemove: () => widget.meetups?.remove(m.id),
      ),
    );
  }

  @override
  void dispose() {
    widget.recorder.removeListener(_onRecorder);
    widget.friends?.removeListener(_onFriends);
    widget.friends?.setMapVisible(false);
    widget.meetups?.removeListener(_onMeetups);
    widget.meetups?.setMapVisible(false);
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
                'initial': f.name.trim().isEmpty ? '?' : String.fromCharCode(f.name.trim().runes.first).toUpperCase(),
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

  /// Your position, friends and meetup pins. The colored trail of the day is
  /// on the Vandaag tab, not here: the live map stays calm.
  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    await map.addGeoJsonSource('friends', _empty);
    await map.addGeoJsonSource('me', _empty);
    // Friends: a dark ring, a thick white border and a big bright dot with
    // the first letter, so they stand out from pistes and your own blue dot.
    await map.addCircleLayer(
      'friends',
      'friends-ring',
      const CircleLayerProperties(
        circleRadius: 17,
        circleColor: '#0A1A2F',
        circleOpacity: ['*', 0.35, ['get', 'opacity']],
      ),
      // Taps go to onMapClick (an interactive layer would swallow them).
      enableInteraction: false,
    );
    await map.addCircleLayer(
      'friends',
      'friends-dot',
      const CircleLayerProperties(
        circleRadius: 13,
        circleColor: ['get', 'color'],
        circleOpacity: ['get', 'opacity'],
        circleStrokeColor: '#FFFFFF',
        circleStrokeWidth: 3.5,
        circleStrokeOpacity: ['get', 'opacity'],
      ),
      // Taps go to onMapClick (an interactive layer would swallow them).
      enableInteraction: false,
    );
    await map.addSymbolLayer(
      'friends',
      'friends-initial',
      const SymbolLayerProperties(
        textField: ['get', 'initial'],
        textFont: ['Noto Sans Medium'],
        textSize: 15,
        textColor: '#0A1A2F',
        textOpacity: ['get', 'opacity'],
        textAllowOverlap: true,
        textIgnorePlacement: true,
      ),
      // Taps go to onMapClick (an interactive layer would swallow them).
      enableInteraction: false,
    );
    await map.addSymbolLayer(
      'friends',
      'friends-name',
      const SymbolLayerProperties(
        textField: ['get', 'name'],
        textFont: ['Noto Sans Medium'],
        textSize: 14,
        textOffset: [0, 1.6],
        textAnchor: 'top',
        textColor: '#0A1A2F',
        textHaloColor: '#FFFFFF',
        textHaloWidth: 2.2,
        textOpacity: ['get', 'opacity'],
        textAllowOverlap: true,
      ),
      // Taps go to onMapClick (an interactive layer would swallow them).
      enableInteraction: false,
    );
    await map.addCircleLayer(
      'me',
      'me-halo',
      const CircleLayerProperties(
        circleRadius: 22,
        circleColor: '#0284C7',
        circleOpacity: 0.18,
      ),
      // Taps go to onMapClick (an interactive layer would swallow them).
      enableInteraction: false,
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
      // Taps go to onMapClick (an interactive layer would swallow them).
      enableInteraction: false,
    );
    // Pins: a red dot at the exact spot (always works), the pin image on top,
    // and the text under it. If the image cannot be added, dot and text remain.
    const pinScale = 3.0;
    var pinImages = true;
    try {
      await map.addImage('meetup-pin', await drawPin(color: meetupColor, scale: pinScale));
      await map.addImage('meetup-pin-draft', await drawPin(color: meetupColor, scale: pinScale, opacity: 0.6));
    } catch (e) {
      debugPrint('pin image: $e');
      pinImages = false;
    }
    for (final (source, image) in [('meetups', 'meetup-pin'), ('meetup-draft', 'meetup-pin-draft')]) {
      await map.addGeoJsonSource(source, _empty);
      await map.addCircleLayer(
        source,
        '$source-dot',
        const CircleLayerProperties(
          circleRadius: 5,
          circleColor: '#E11D48',
          circleStrokeColor: '#FFFFFF',
          circleStrokeWidth: 2,
        ),
        // Taps go to onMapClick (an interactive layer would swallow them).
        enableInteraction: false,
      );
      await map.addSymbolLayer(
        source,
        '$source-pin',
        SymbolLayerProperties(
          iconImage: pinImages ? image : null,
          iconSize: 1 / pinScale,
          iconAnchor: 'bottom',
          iconAllowOverlap: true,
          textField: ['get', 'label'],
          textFont: const ['Noto Sans Medium'],
          textSize: 13,
          textAnchor: 'top',
          textOffset: const [0, 0.3],
          textColor: '#9F1239',
          textHaloColor: '#FFFFFF',
          textHaloWidth: 1.8,
          textAllowOverlap: true,
        ),
        // Taps go to onMapClick (an interactive layer would swallow them).
        enableInteraction: false,
      );
    }
    _styleReady = true;
    _drawnPoints = -1;
    await _drawPosition();
    await _drawFriends();
    await _drawMeetups();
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
      return;
    }
    final last = pts.last;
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

  void _onCameraIdle() {
    final c = _map?.cameraPosition;
    if (c == null) return;
    if ((c.bearing - _bearing).abs() > 0.5 || (c.tilt - _tilt).abs() > 0.5) {
      setState(() {
        _bearing = c.bearing;
        _tilt = c.tilt;
      });
    }
  }

  Future<void> _resetNorth() async {
    final map = _map;
    if (map == null) return;
    await map.animateCamera(CameraUpdate.bearingTo(0));
    await map.animateCamera(CameraUpdate.tiltTo(0));
    setState(() {
      _bearing = 0;
      _tilt = 0;
    });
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
    final nextMeetup = widget.meetups?.next;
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
                        zoom: _startZoom,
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
                      // Our own compass sits in the button column (the built-in
                      // one ignores its margins on the web and overlapped them).
                      compassEnabled: false,
                      trackCameraPosition: true,
                      // Our own AttributionBar is always visible instead.
                      attributionEnabled: false,
                      foregroundLoadColor: AppColors.map,
                      onMapCreated: (c) => _map = c,
                      onStyleLoadedCallback: _onStyleLoaded,
                      onCameraIdle: _onCameraIdle,
                      onMapClick: _onMapClick,
                      onMapLongClick: _onMapLongClick,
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _StatusPill(
                                    name: m.name,
                                    offline: widget.worksOffline,
                                  ),
                                  if (nextMeetup != null) ...[
                                    const SizedBox(height: 8),
                                    MeetupChip(
                                      meetup: nextMeetup,
                                      now: widget.now(),
                                      onTap: () => _showMeetup(nextMeetup),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            MapButtonColumn(
                              bearing: _bearing,
                              tilt: _tilt,
                              onLayers: _showLayers,
                              onLegend: () =>
                                  MapLegend.show(context, showMeetups: widget.meetups != null, showTrail: false),
                              onNorth: _resetNorth,
                              onMeetup: widget.meetups == null ? null : _startPicking,
                              onEmergency: () => EmergencySheet.show(context, widget.area.manifest),
                              picking: _picking,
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
                  if (_picking) ...[
                    // The pin stands still in the middle; you move the map under it.
                    const Positioned.fill(child: IgnorePointer(child: Center(child: _CenterPin()))),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: _PickBar(
                        onCancel: () => setState(() => _picking = false),
                        onConfirm: _confirmPin,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            LivePanel(
              recorder: widget.recorder,
              onStart: widget.onStartRecording,
              onStartTestRide: widget.onStartTestRide,
              battery: widget.battery,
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

/// The pin in the middle of the map while you place it; its point is the center.
class _CenterPin extends StatelessWidget {
  const _CenterPin();

  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: const Offset(0, -24),
        child: const Icon(
          Icons.location_on,
          size: 52,
          color: meetupColor,
          shadows: [Shadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 2))],
        ),
      );
}

/// "Schuif de kaart tot de pin goed staat" with Annuleren / Pin hier zetten.
class _PickBar extends StatelessWidget {
  const _PickBar({required this.onCancel, required this.onConfirm});

  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Schuif de kaart tot de pin op de goede plek staat, of tik op de plek.',
                  style: TextStyle(fontSize: 14, color: AppColors.text)),
              const SizedBox(height: 10),
              Row(
                children: [
                  TextButton(onPressed: onCancel, child: const Text('Annuleren')),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: onConfirm,
                    icon: const Icon(Icons.location_on),
                    label: const Text('Pin hier zetten'),
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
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
