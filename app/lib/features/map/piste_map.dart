import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/areas/area_store.dart';
import '../../data/areas/areas_repository.dart';
import '../../tracking/analysis/area_geo.dart';
import '../../widgets/attribution_bar.dart';

/// Map color of a piste class, as MapLibre wants it.
String pisteHex(String cls) => switch (cls) {
      'blue' => '#2563EB',
      'red' => '#DC2626',
      'black' => '#111827',
      'skiroute' => '#EA580C',
      _ => '#0284C7',
    };

/// GeoJSON of one piste from the area package, or null when it is not in it.
Map<String, Object>? pisteGeoJson(AreaGeo geo, String pisteId) {
  final piste = geo.pistes.where((p) => p.osmId == pisteId).firstOrNull;
  if (piste == null) return null;
  return {
    'type': 'FeatureCollection',
    'features': [
      {
        'type': 'Feature',
        'properties': <String, Object>{},
        'geometry': {
          'type': 'LineString',
          'coordinates': [for (final c in piste.line.coords) [c.lon, c.lat]],
        },
      },
    ],
  };
}

/// Small map that shows which piste a competition is about: the piste
/// highlighted on the offline map, zoomed to fit.
class PisteMap extends StatefulWidget {
  const PisteMap({
    super.key,
    required this.area,
    required this.repository,
    required this.pisteId,
    required this.pisteClass,
  });

  final InstalledArea area;
  final AreasRepository repository;
  final String pisteId;
  final String pisteClass;

  @override
  State<PisteMap> createState() => _PisteMapState();
}

class _PisteMapState extends State<PisteMap> {
  late final Future<String> _style = widget.repository.style(widget.area);
  late final Future<AreaGeo> _geo = widget.repository.geo(widget.area);
  MapLibreMapController? _map;
  bool _missing = false;

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    final geo = await _geo;
    final piste = geo.pistes.where((p) => p.osmId == widget.pisteId).firstOrNull;
    final data = pisteGeoJson(geo, widget.pisteId);
    if (piste == null || data == null) {
      if (mounted) setState(() => _missing = true);
      return;
    }
    await map.addGeoJsonSource('piste', data);
    await map.addLineLayer(
      'piste',
      'piste-casing',
      const LineLayerProperties(lineColor: '#FFFFFF', lineWidth: 10, lineJoin: 'round', lineCap: 'round'),
    );
    await map.addLineLayer(
      'piste',
      'piste-line',
      LineLayerProperties(
        lineColor: pisteHex(widget.pisteClass),
        lineWidth: 6,
        lineJoin: 'round',
        lineCap: 'round',
      ),
    );
    final l = piste.line;
    await map.moveCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(southwest: LatLng(l.minLat, l.minLon), northeast: LatLng(l.maxLat, l.maxLon)),
      left: 30,
      top: 30,
      right: 30,
      bottom: 30,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.area.manifest;
    return FutureBuilder<String>(
      future: _style,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const ColoredBox(color: AppColors.map, child: Center(child: CircularProgressIndicator()));
        }
        return Stack(
          children: [
            Positioned.fill(
              child: MapLibreMap(
                styleString: snapshot.data!,
                initialCameraPosition: CameraPosition(target: LatLng(m.center[1], m.center[0]), zoom: 12.5),
                minMaxZoomPreference: const MinMaxZoomPreference(10, 17.5),
                compassEnabled: false,
                attributionEnabled: false,
                rotateGesturesEnabled: false,
                tiltGesturesEnabled: false,
                foregroundLoadColor: AppColors.map,
                // Inside a scrolling sheet the map keeps its own gestures.
                gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
                onMapCreated: (c) => _map = c,
                onStyleLoadedCallback: _onStyleLoaded,
              ),
            ),
            if (_missing)
              const Positioned(
                left: 8,
                right: 8,
                top: 8,
                child: Text('Deze piste staat niet in je kaartpakket.',
                    style: TextStyle(fontSize: 13, color: AppColors.background)),
              ),
            Positioned(
              left: 6,
              bottom: 6,
              right: 6,
              child: Align(alignment: Alignment.bottomLeft, child: AttributionBar(text: m.attribution)),
            ),
          ],
        );
      },
    );
  }
}
