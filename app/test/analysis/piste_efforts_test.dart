import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/tracking/analysis/area_geo.dart';
import 'package:skitracker/tracking/analysis/day_analysis.dart';
import 'package:skitracker/tracking/analysis/geo.dart';
import 'package:skitracker/tracking/analysis/gpx.dart';
import 'package:skitracker/tracking/analysis/piste_efforts.dart';
import 'package:skitracker/tracking/analysis/track_point.dart';

import 'day_analysis_test.dart' show loadGeo, testdata;

void main() {
  final geo = loadGeo();
  final analyzer = DayAnalyzer(geo);

  group('test day', () {
    final day = analyzer.analyze(parseGpx(File('$testdata/flachau-testdag.gpx').readAsStringSync()));
    final perRun = pisteEffortsPerRun(day, geo);

    test('one list per run, and full descents are found', () {
      expect(perRun.length, day.runs.length);
      expect(perRun.expand((e) => e), isNotEmpty);
    });

    test('every effort lies inside its run, on a piste of that run', () {
      for (final (i, run) in day.runs.indexed) {
        for (final e in perRun[i]) {
          expect(e.start.isBefore(run.start), isFalse, reason: e.label);
          expect(e.end.isAfter(run.end), isFalse, reason: e.label);
          expect(run.pistes, contains(e.label));
          expect(e.avgKmh, inInclusiveRange(5, 110));
          expect(e.lengthM, greaterThanOrEqualTo(250));
        }
      }
    });

    test('json round trip', () {
      final e = perRun.expand((e) => e).first;
      final back = PisteEffort.fromJson(e.toJson())!;
      expect(back.pisteId, e.pisteId);
      expect(back.seconds, closeTo(e.seconds, 0.1));
      expect(back.lengthM, closeTo(e.lengthM, 1));
    });
  });

  group('made-up descents of one piste', () {
    // A long piste with a name, as in the competitions.
    final piste = geo.pistes
        .where((p) => p.label != null && p.osmId.isNotEmpty && !p.isArea && p.line.lengthM > 800)
        .reduce((a, b) => a.line.lengthM >= b.line.lengthM ? a : b);
    final base = DateTime.utc(2027, 1, 15, 10);

    /// Rides the line from fraction [from] to [to] at [ms] m/s, one fix per second,
    /// starting and ending 60 m beyond the piste so the gates are crossed.
    List<TrackPoint> ride(double from, double to, {double ms = 12, Duration? stopAt}) {
      final coords = piste.line.coords;
      final cum = <double>[0];
      for (var i = 1; i < coords.length; i++) {
        cum.add(cum.last + haversineM(coords[i - 1].lon, coords[i - 1].lat, coords[i].lon, coords[i].lat));
      }
      LonLat at(double m) {
        final d = m.clamp(0.0, cum.last);
        var i = 1;
        while (i < cum.length - 1 && cum[i] < d) {
          i++;
        }
        final t = cum[i] == cum[i - 1] ? 0.0 : (d - cum[i - 1]) / (cum[i] - cum[i - 1]);
        return LonLat(coords[i - 1].lon + (coords[i].lon - coords[i - 1].lon) * t,
            coords[i - 1].lat + (coords[i].lat - coords[i - 1].lat) * t);
      }

      final a = from * cum.last, b = to * cum.last;
      final dir = b >= a ? 1 : -1;
      final pts = <TrackPoint>[];
      var time = base;
      final steps = ((b - a).abs() / ms).ceil();
      for (var s = 0; s <= steps; s++) {
        final m = a + dir * s * ms;
        final p = at(m);
        pts.add(TrackPoint(time: time, lat: p.lat, lon: p.lon, gpsAlt: 2000 - s * 3.0, accuracy: 5, speed: ms));
        time = time.add(const Duration(seconds: 1));
        if (stopAt != null && s == steps ~/ 2) time = time.add(stopAt);
      }
      return pts;
    }

    /// One run over these points, so the gate logic is tested on its own.
    DayAnalysis asRun(List<TrackPoint> pts) => DayAnalysis(
          points: pts,
          altitude: [for (final p in pts) p.gpsAlt],
          segments: [
            Segment(
              type: SegmentType.run,
              start: pts.first.time,
              end: pts.last.time,
              pistes: [piste.label!],
              firstIndex: 0,
              lastIndex: pts.length - 1,
            ),
          ],
        );

    PisteEffort? effortOf(List<TrackPoint> pts) =>
        pisteEffortsPerRun(asRun(pts), geo).single.where((e) => e.pisteId == piste.osmId).firstOrNull;

    test('top to bottom counts, with the time between the gates', () {
      final e = effortOf(ride(0, 1))!;
      // 90 % of the piste at 12 m/s.
      expect(e.seconds, closeTo(piste.line.lengthM * 0.9 / 12, 1.5));
      expect(e.avgKmh, closeTo(12 * 3.6, 1.5));
    });

    test('the other way along the line counts too (some pistes are drawn uphill)', () {
      expect(effortOf(ride(1, 0)), isNotNull);
    });

    test('half a piste does not count', () {
      expect(effortOf(ride(0, 0.6)), isNull);
      expect(effortOf(ride(0.4, 1)), isNull);
    });

    test('a long gap without fixes on the piste does not count', () {
      expect(effortOf(ride(0, 1, stopAt: const Duration(seconds: 40))), isNull);
    });

    test('an impossible average speed is a GPS error', () {
      expect(effortOf(ride(0, 1, ms: 40)), isNull);
    });
  });

  test('piste areas (polygons) are no competition', () {
    final areas = geo.pistes.where((p) => p.isArea).toList();
    expect(areas, isNotEmpty);
    final day = analyzer.analyze(parseGpx(File('$testdata/flachau-testdag.gpx').readAsStringSync()));
    final ids = {for (final a in areas) a.osmId};
    expect(pisteEffortsPerRun(day, geo).expand((e) => e).where((e) => ids.contains(e.pisteId)), isEmpty);
  });

  test('pistes without an OSM id or name are skipped', () {
    final anonymous = AreaGeo(lifts: [], huts: [], pistes: [
      for (final p in geo.pistes) PisteLine(name: null, ref: null, pisteClass: p.pisteClass, line: p.line),
    ]);
    final day = analyzer.analyze(parseGpx(File('$testdata/flachau-testdag.gpx').readAsStringSync()));
    expect(pisteEffortsPerRun(day, anonymous).expand((e) => e), isEmpty);
  });

  group('piste label', () {
    test('number and name, like the piste map', () {
      expect(pisteLabel('Kammabfahrt', '24b'), '24b Kammabfahrt');
      expect(pisteLabel('12 Abfahrt "Rote 8er"', '12'), '12 Abfahrt "Rote 8er"', reason: 'number already in the name');
      expect(pisteLabel('Abfahrt Grafenberg, Piste Grafenberg Schlepplift', '22, 23a'),
          '22 Abfahrt Grafenberg, Piste Grafenberg Schlepplift');
      expect(pisteLabel(null, '24'), 'Piste 24');
      expect(pisteLabel('Familienabfahrt', null), 'Familienabfahrt');
      expect(pisteLabel(null, null), isNull);
    });
  });
}
