import 'package:maplibre_gl/maplibre_gl.dart';

import 'trail_geojson.dart';

/// Map layers for your trail (see [trailGeoJson]): runs colored by speed on
/// a white casing, lifts dashed grey, the rest thin blue.
abstract final class TrailLayers {
  static const source = 'trail';

  static const _empty = {'type': 'FeatureCollection', 'features': <Object>[]};

  /// `hl` is 0 for runs that are not selected while another one is.
  static const _fade = ['case', ['==', ['get', 'hl'], 0], 0.3, 1.0];

  static Future<void> add(MapLibreMapController map) async {
    await map.addGeoJsonSource(source, _empty);
    await map.addLineLayer(
      source,
      'trail-other',
      const LineLayerProperties(
        lineColor: '#0284C7',
        lineWidth: 3,
        lineOpacity: 0.6,
        lineJoin: 'round',
        lineCap: 'round',
      ),
      filter: ['==', ['get', 'kind'], TrailKind.other],
    );
    await map.addLineLayer(
      source,
      'trail-lift',
      const LineLayerProperties(
        lineColor: '#475569',
        lineWidth: 3,
        lineOpacity: 0.85,
        lineDasharray: [1.5, 1.5],
      ),
      filter: ['==', ['get', 'kind'], TrailKind.lift],
    );
    await map.addLineLayer(
      source,
      'trail-run-casing',
      const LineLayerProperties(
        lineColor: '#FFFFFF',
        lineWidth: ['case', ['==', ['get', 'hl'], 1], 10, 7],
        lineOpacity: _fade,
        lineJoin: 'round',
        lineCap: 'round',
      ),
      filter: ['==', ['get', 'kind'], TrailKind.run],
    );
    await map.addLineLayer(
      source,
      'trail-run',
      LineLayerProperties(
        lineColor: [
          'interpolate',
          ['linear'],
          ['get', 'kmh'],
          for (final (kmh, color) in trailSpeedStops) ...[kmh, color],
        ],
        lineWidth: const ['case', ['==', ['get', 'hl'], 1], 6, 4],
        lineOpacity: _fade,
        lineJoin: 'round',
        lineCap: 'round',
      ),
      filter: ['==', ['get', 'kind'], TrailKind.run],
    );
    await map.addSymbolLayer(
      source,
      'trail-top',
      const SymbolLayerProperties(
        textField: ['get', 'label'],
        textFont: ['Noto Sans Medium'],
        textSize: 13,
        textColor: '#0A1A2F',
        textHaloColor: '#FFFFFF',
        textHaloWidth: 2,
        textOffset: [0, -1.2],
        textAllowOverlap: true,
      ),
      filter: ['==', ['get', 'kind'], TrailKind.top],
    );
  }

  static Future<void> set(MapLibreMapController map, Map<String, Object> geojson) =>
      map.setGeoJsonSource(source, geojson);

  static Future<void> clear(MapLibreMapController map) => map.setGeoJsonSource(source, _empty);
}
