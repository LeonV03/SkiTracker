import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/features/map/trail_geojson.dart';
import 'package:skitracker/tracking/analysis/day_analysis.dart';
import 'package:skitracker/tracking/analysis/gpx.dart';

import '../analysis/day_analysis_test.dart' show loadGeo, testdata;

void main() {
  final pts = parseGpx(File('$testdata/flachau-testdag.gpx').readAsStringSync());
  final day = DayAnalyzer(loadGeo()).analyze(pts);

  List<Map<String, dynamic>> featuresOf(Map<String, Object> fc) =>
      (fc['features']! as List).cast<Map<String, dynamic>>();
  String kindOf(Map<String, dynamic> f) => (f['properties'] as Map)['kind'] as String;

  test('runs become speed-colored pieces, lifts one dashed line each', () {
    final f = featuresOf(trailGeoJson(day, pts));
    final runPieces = f.where((x) => kindOf(x) == TrailKind.run).toList();
    final lifts = f.where((x) => kindOf(x) == TrailKind.lift).toList();

    expect(lifts.length, day.lifts.length);
    // Every run is drawn, in pieces.
    final runIds = runPieces.map((x) => (x['properties'] as Map)['run']).toSet();
    expect(runIds.length, day.runs.length);
    expect(runPieces.length, greaterThan(day.runs.length * 5));

    // Piece speeds are plausible and the fastest is close to the day's top speed
    // (pieces average ~40 m, the top speed is held for 3 s: same ballpark).
    final speeds = [for (final x in runPieces) ((x['properties'] as Map)['kmh'] as num).toDouble()];
    expect(speeds.every((v) => v >= 0 && v < 130), isTrue);
    expect(speeds.reduce((a, b) => a > b ? a : b), closeTo(day.stats.topSpeedKmh, 15));
    expect(f.where((x) => kindOf(x) == TrailKind.top), isEmpty);
  });

  test('a highlighted run fades the others and gets a top-speed label', () {
    final f = featuresOf(trailGeoJson(day, pts, highlightRun: 2));
    final hl = {
      for (final x in f.where((x) => kindOf(x) == TrailKind.run))
        (x['properties'] as Map)['run']: (x['properties'] as Map)['hl'],
    };
    expect(hl[2], 1);
    expect(hl.entries.where((e) => e.key != 2).every((e) => e.value == 0), isTrue);
    final top = f.singleWhere((x) => kindOf(x) == TrailKind.top);
    expect((top['properties'] as Map)['label'], '${day.runs.elementAt(2).topSpeedKmh.round()} km/u');
  });

  test('without an analysis (first half minute) the fixes are one plain line', () {
    final f = featuresOf(trailGeoJson(null, pts.take(30).toList()));
    expect(f.map(kindOf), [TrailKind.other]);
  });

  test('fixes newer than the analysis are drawn as a tail', () {
    final early = DayAnalyzer(loadGeo()).analyze(pts.take(pts.length ~/ 2).toList());
    final f = featuresOf(trailGeoJson(early, pts));
    final last = f.lastWhere((x) => kindOf(x) == TrailKind.other);
    final coords = (last['geometry'] as Map)['coordinates'] as List;
    expect(coords.last, [pts.last.lon, pts.last.lat]);
  });

  test('long days are thinned out', () {
    final f = featuresOf(trailGeoJson(day, pts, maxVertices: 500));
    final vertices = f
        .where((x) => (x['geometry'] as Map)['type'] == 'LineString')
        .fold<int>(0, (n, x) => n + ((x['geometry'] as Map)['coordinates'] as List).length);
    expect(vertices, lessThan(pts.length ~/ 2));
  });

  test('runBounds covers the run', () {
    final b = runBounds(day, 0)!;
    final r = day.runs.first;
    final p = day.points[(r.firstIndex + r.lastIndex) ~/ 2];
    expect(p.lon, inInclusiveRange(b[0], b[2]));
    expect(p.lat, inInclusiveRange(b[1], b[3]));
    expect(runBounds(day, 999), isNull);
  });
}
