import 'dart:math' as math;

import '../../tracking/analysis/day_analysis.dart';
import '../../tracking/analysis/geo.dart';
import '../../tracking/analysis/track_point.dart';

/// Kinds of trail pieces; the map styles each one differently (see [TrailLayers]).
abstract final class TrailKind {
  /// Part of a run, colored by speed.
  static const run = 'run';

  /// A lift ride: dashed grey line.
  static const lift = 'lift';

  /// Not analysed yet (the last half minute) or moving but not a run.
  static const other = 'other';

  /// Label with the top speed of the selected run.
  static const top = 'top';
}

/// Speed scale of the trail, shared by the map and the legend (km/h → color).
const trailSpeedStops = <(double, String)>[
  (0, '#22C55E'),
  (30, '#FACC15'),
  (60, '#D946EF'),
];

/// Builds the GeoJSON of your day for the map.
///
/// Runs are cut into short pieces that each carry their average speed, so
/// the line can be colored by speed without `line-gradient` (works the same
/// on phones and in the browser). [highlightRun] (index into the runs of
/// [analysis]) marks one run; the others get `hl: 0` so they can fade.
Map<String, Object> trailGeoJson(
  DayAnalysis? analysis,
  List<TrackPoint> live, {
  int? highlightRun,
  int maxVertices = 2500,
}) {
  final features = <Map<String, Object>>[];
  final pts = analysis?.points ?? const <TrackPoint>[];
  final total = math.max(pts.length, live.length);
  // Keep the map light: thin out long days.
  final step = math.max(1, total ~/ maxVertices);

  void line(String kind, List<TrackPoint> part, [Map<String, Object> extra = const {}]) {
    if (part.length < 2) return;
    features.add({
      'type': 'Feature',
      'properties': {'kind': kind, ...extra},
      'geometry': {
        'type': 'LineString',
        'coordinates': [for (final p in part) [p.lon, p.lat]],
      },
    });
  }

  List<TrackPoint> range(List<TrackPoint> src, int a, int b) => [
        for (var i = a; i < b; i += step) src[i],
        src[b],
      ];

  var covered = 0;
  if (analysis != null && pts.length >= 2) {
    var runIndex = -1;
    var cursor = 0;
    for (final s in analysis.segments) {
      if (s.firstIndex > cursor) line(TrailKind.other, range(pts, cursor, s.firstIndex));
      switch (s.type) {
        case SegmentType.lift:
          line(TrailKind.lift, range(pts, s.firstIndex, s.lastIndex));
        case SegmentType.run:
          runIndex++;
          final hl = highlightRun == null ? -1 : (highlightRun == runIndex ? 1 : 0);
          _runPieces(pts, s, step, runIndex, hl, features);
        case SegmentType.queue || SegmentType.pause || SegmentType.hut:
          // Standing still: nothing to draw.
          break;
      }
      cursor = math.max(cursor, s.lastIndex);
    }
    if (cursor < pts.length - 1) line(TrailKind.other, range(pts, cursor, pts.length - 1));
    covered = pts.length;
  }

  // Fixes newer than the last analysis (it runs every 30 s while recording).
  final lastAnalysed = covered == 0 ? null : pts.last.time;
  final tail = lastAnalysed == null ? live : [for (final p in live) if (!p.time.isBefore(lastAnalysed)) p];
  if (tail.length >= 2) line(TrailKind.other, range(tail, 0, tail.length - 1));

  return {'type': 'FeatureCollection', 'features': features};
}

/// Pieces of about 40 m (at least 3 fixes) with their average speed.
void _runPieces(
  List<TrackPoint> pts,
  Segment run,
  int step,
  int runIndex,
  int hl,
  List<Map<String, Object>> out,
) {
  var start = run.firstIndex;
  var bestKmh = -1.0;
  List<double>? bestAt;
  while (start < run.lastIndex) {
    var end = start;
    var dist = 0.0;
    while (end < run.lastIndex && (dist < 40 || end - start < 2 * step)) {
      end++;
      dist += haversineM(pts[end - 1].lon, pts[end - 1].lat, pts[end].lon, pts[end].lat);
    }
    final secs = pts[end].time.difference(pts[start].time).inMilliseconds / 1000;
    final kmh = secs <= 0 ? 0.0 : dist / secs * 3.6;
    out.add({
      'type': 'Feature',
      'properties': {'kind': TrailKind.run, 'kmh': _round(kmh), 'run': runIndex, 'hl': hl},
      'geometry': {
        'type': 'LineString',
        'coordinates': [
          for (var i = start; i < end; i += step) [pts[i].lon, pts[i].lat],
          [pts[end].lon, pts[end].lat],
        ],
      },
    });
    if (kmh > bestKmh) {
      bestKmh = kmh;
      final mid = (start + end) ~/ 2;
      bestAt = [pts[mid].lon, pts[mid].lat];
    }
    start = end;
  }
  if (hl == 1 && bestAt != null) {
    out.add({
      'type': 'Feature',
      'properties': {'kind': TrailKind.top, 'label': '${run.topSpeedKmh.round()} km/u'},
      'geometry': {'type': 'Point', 'coordinates': bestAt},
    });
  }
}

double _round(double v) => (v * 10).roundToDouble() / 10;

/// Bounds (west, south, east, north) of one run, to zoom the map to it.
List<double>? runBounds(DayAnalysis analysis, int runIndex) {
  final run = analysis.runs.elementAtOrNull(runIndex);
  if (run == null) return null;
  var w = 180.0, s = 90.0, e = -180.0, n = -90.0;
  for (var i = run.firstIndex; i <= run.lastIndex; i++) {
    final p = analysis.points[i];
    w = math.min(w, p.lon);
    e = math.max(e, p.lon);
    s = math.min(s, p.lat);
    n = math.max(n, p.lat);
  }
  return [w, s, e, n];
}
