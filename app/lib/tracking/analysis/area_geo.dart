import 'dart:convert';

import 'geo.dart';

class LiftLine {
  LiftLine({required this.osmId, required this.name, required this.type, required this.line});

  final String osmId;
  final String name;
  final String type;

  /// Drawn from the bottom station to the top station (OSM convention).
  final Polyline line;
}

class PisteLine {
  PisteLine({
    required this.name,
    required this.ref,
    required this.pisteClass,
    required this.line,
    this.osmId = '',
    this.isArea = false,
  });

  /// A piste area (polygon), here as its outer ring: no start or finish.
  final bool isArea;

  /// e.g. `way/23659563`; identifies the piste for the competitions.
  final String osmId;
  final String? name;
  final String? ref;

  /// blue, red, black, skiroute or unknown.
  final String pisteClass;
  final Polyline line;

  /// What the app shows: number and name as on the piste map ("24a Kammabfahrt"),
  /// only one of them when the other is missing ("Piste 24", "Familienabfahrt").
  String? get label => pisteLabel(name, ref);
}

/// See [PisteLine.label]. OSM sometimes has "22, 23a": the first number counts.
String? pisteLabel(String? name, String? ref) {
  final r = ref?.split(RegExp(r'[,;]')).first.trim();
  final n = name?.trim();
  if (r == null || r.isEmpty) return n == null || n.isEmpty ? null : n;
  if (n == null || n.isEmpty) return 'Piste $r';
  if (RegExp('^${RegExp.escape(r)}(?![0-9a-zA-Z])').hasMatch(n)) return n;
  return '$r $n';
}

class Hut {
  const Hut(this.name, this.position);

  final String? name;
  final LonLat position;
}

/// Lifts, pistes and huts of one area, from the package's GeoJSON files.
class AreaGeo {
  AreaGeo({required this.lifts, required this.pistes, required this.huts});

  factory AreaGeo.fromGeoJson({
    required String lifts,
    required String pistes,
    required String huts,
  }) {
    final result = AreaGeo(lifts: [], pistes: [], huts: []);
    for (final f in _features(lifts)) {
      final coords = _line(f);
      if (coords == null) continue;
      final p = f['properties'] as Map<String, dynamic>;
      result.lifts.add(LiftLine(
        osmId: p['osm_id'] as String? ?? '',
        name: p['name'] as String? ?? (p['type'] as String? ?? 'Lift'),
        type: p['type'] as String? ?? 'unknown',
        line: Polyline(coords),
      ));
    }
    for (final f in _features(pistes)) {
      final coords = _line(f);
      if (coords == null) continue;
      final p = f['properties'] as Map<String, dynamic>;
      result.pistes.add(PisteLine(
        osmId: p['osm_id'] as String? ?? '',
        isArea: (f['geometry'] as Map<String, dynamic>)['type'] == 'Polygon',
        name: p['name'] as String?,
        ref: p['ref'] as String?,
        pisteClass: p['class'] as String? ?? 'unknown',
        line: Polyline(coords),
      ));
    }
    for (final f in _features(huts)) {
      final g = f['geometry'] as Map<String, dynamic>;
      if (g['type'] != 'Point') continue;
      final c = g['coordinates'] as List;
      result.huts.add(Hut((f['properties'] as Map<String, dynamic>)['name'] as String?,
          LonLat((c[0] as num).toDouble(), (c[1] as num).toDouble())));
    }
    return result;
  }

  final List<LiftLine> lifts;
  final List<PisteLine> pistes;
  final List<Hut> huts;

  static List<Map<String, dynamic>> _features(String geojson) =>
      ((jsonDecode(geojson) as Map<String, dynamic>)['features'] as List)
          .cast<Map<String, dynamic>>();

  /// LineStrings as-is; Polygons (piste areas) by their outer ring.
  static List<LonLat>? _line(Map<String, dynamic> feature) {
    final g = feature['geometry'] as Map<String, dynamic>;
    final List raw;
    if (g['type'] == 'LineString') {
      raw = g['coordinates'] as List;
    } else if (g['type'] == 'Polygon') {
      raw = (g['coordinates'] as List).first as List;
    } else {
      return null;
    }
    if (raw.length < 2) return null;
    return [
      for (final c in raw) LonLat(((c as List)[0] as num).toDouble(), (c[1] as num).toDouble()),
    ];
  }

  /// Nearest piste within [maxM], or null.
  PisteLine? nearestPiste(double lon, double lat, {double maxM = 35}) {
    PisteLine? best;
    var bestD = maxM;
    for (final p in pistes) {
      if (!p.line.near(lon, lat, maxM)) continue;
      final d = p.line.project(lon, lat).distanceM;
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    return best;
  }

  /// Nearest hut within [maxM], or null.
  Hut? nearestHut(double lon, double lat, {double maxM = 40}) {
    Hut? best;
    var bestD = maxM;
    for (final h in huts) {
      final d = haversineM(lon, lat, h.position.lon, h.position.lat);
      if (d < bestD) {
        bestD = d;
        best = h;
      }
    }
    return best;
  }
}
