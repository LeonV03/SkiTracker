import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/tracking/analysis/area_geo.dart';
import 'package:skitracker/tracking/analysis/day_analysis.dart';
import 'package:skitracker/tracking/analysis/gpx.dart';
import 'package:skitracker/tracking/analysis/piste_efforts.dart';
import 'package:skitracker/tracking/analysis/track_point.dart';

const testdata = '../testdata';

AreaGeo loadGeo() {
  String read(String n) => File('$testdata/snow-space-salzburg/$n.geojson').readAsStringSync();
  return AreaGeo.fromGeoJson(lifts: read('lifts'), pistes: read('pistes'), huts: read('huts'));
}

Map<String, dynamic> expected() => jsonDecode(
    File('$testdata/flachau-testdag.expected.json').readAsStringSync()) as Map<String, dynamic>;

List<Map<String, dynamic>> expectedOf(String type) => [
      for (final s in expected()['segments'] as List)
        if ((s as Map<String, dynamic>)['type'] == type) s,
    ];

DateTime t(String iso) => DateTime.parse(iso);

void main() {
  final geo = loadGeo();
  final analyzer = DayAnalyzer(geo);
  final day = analyzer.analyze(parseGpx(File('$testdata/flachau-testdag.gpx').readAsStringSync()));
  final bad = analyzer.analyze(parseGpx(File('$testdata/gps-uitschieters.gpx').readAsStringSync()));

  void expectSameDay(DayAnalysis d, {required String label}) {
    final runs = d.runs.toList();
    final lifts = d.lifts.toList();
    final wantRuns = expectedOf('run');
    final wantLifts = expectedOf('lift');

    expect(lifts.map((l) => l.name!.toLowerCase()).toList(),
        wantLifts.map((l) => (l['name'] as String).toLowerCase()).toList(),
        reason: '$label: lifts in order');
    expect(runs.length, wantRuns.length, reason: '$label: number of runs');

    for (var i = 0; i < runs.length; i++) {
      final got = runs[i], want = wantRuns[i];
      final why = '$label run ${i + 1} (${want['start']})';
      // Starts can differ by the time spent standing at the top station.
      expect(got.start.difference(t(want['start'] as String)).inSeconds.abs(), lessThan(75), reason: why);
      expect(got.end.difference(t(want['end'] as String)).inSeconds.abs(), lessThan(30), reason: why);
      expect(got.distanceM, closeTo((want['distance_m'] as num).toDouble(), 0.08 * (want['distance_m'] as num) + 40), reason: why);
      expect(got.verticalM, closeTo((want['vertical_m'] as num).toDouble(), 25), reason: why);
      expect(got.topSpeedKmh, closeTo((want['top_speed_kmh'] as num).toDouble(), 4), reason: why);
      // Expected names are OSM names; the app shows "number name".
      final osmNames = (want['pistes'] as List).cast<String>().toSet();
      final wantPistes = {
        for (final p in geo.pistes)
          if (osmNames.contains(p.name) || osmNames.contains(p.ref)) ?p.label,
      };
      expect(got.pistes.toSet().intersection(wantPistes), isNotEmpty, reason: '$why pistes ${got.pistes}');
    }

    final huts = d.segments.where((s) => s.type == SegmentType.hut).toList();
    expect(huts.map((h) => h.name), ['Birkhahnalm'], reason: '$label: hut');
    final wantHut = expectedOf('hut').single;
    expect(huts.single.duration.inSeconds, closeTo(wantHut['duration_s'] as int, 90));

    final pauses = d.segments.where((s) => s.type == SegmentType.pause).toList();
    expect(pauses.length, 1, reason: '$label: one photo stop');

    final s = d.stats;
    final sum = expected()['summary'] as Map<String, dynamic>;
    expect(s.topSpeedKmh, closeTo((sum['top_speed_kmh'] as num).toDouble(), 4));
    expect(s.skiDistanceM, closeTo((sum['ski_distance_m'] as num).toDouble(), 0.05 * (sum['ski_distance_m'] as num)));
    expect(s.verticalDownM, closeTo((sum['vertical_down_m'] as num).toDouble(), 0.05 * (sum['vertical_down_m'] as num)));
    expect(s.verticalUpM, closeTo((sum['vertical_up_lift_m'] as num).toDouble(), 0.05 * (sum['vertical_up_lift_m'] as num)));
  }

  test('test day: lifts, runs, hut, pause and totals match the truth', () {
    expectSameDay(day, label: 'testdag');
  });

  test('outliers do not change the result', () {
    expectSameDay(bad, label: 'uitschieters');
    // The 140 km/h spike must not become the top speed.
    expect(bad.stats.topSpeedKmh, lessThan(80));
  });

  test('queues are found at the bottom of the next lift', () {
    final queues = day.segments.where((s) => s.type == SegmentType.queue).toList();
    // Not every queue is long enough to stand out, but most are.
    expect(queues.length, greaterThanOrEqualTo(expectedOf('queue').length - 4));
    for (final q in queues) {
      final next = day.segments[day.segments.indexOf(q) + 1];
      expect(next.type, SegmentType.lift);
      expect(q.name, next.name);
    }
  });

  test('a stuck barometer (flat while the GPS climbs) is ignored', () {
    final pts = parseGpx(File('$testdata/flachau-testdag.gpx').readAsStringSync());
    final stuck = [for (final p in pts) p.copyWith(baroAlt: 0.5 + (p.time.second % 3) * 0.1)];
    expect(analyzer.useBarometer(stuck), isFalse);
    final d = analyzer.analyze(stuck);
    expect(d.runs.length, expectedOf('run').length);
    // A working barometer that follows the GPS is used.
    final good = [for (final p in pts) p.copyWith(baroAlt: p.gpsAlt! + 12)];
    expect(analyzer.useBarometer(good), isTrue);
  });

  test('cleaning drops impossible jumps', () {
    final base = DateTime.utc(2027, 1, 15, 9);
    TrackPoint p(int s, double lat) => TrackPoint(time: base.add(Duration(seconds: s)), lat: lat, lon: 13.3);
    final cleaned = analyzer.clean([
      p(0, 47.30000),
      p(1, 47.30010), // 11 m/s: fine
      p(2, 47.30300), // 320 m in 1 s: GPS jump
      p(3, 47.30020),
    ]);
    expect(cleaned.map((x) => x.lat), [47.30000, 47.30010, 47.30020]);
  });

  test('inaccurate fixes are dropped', () {
    final base = DateTime.utc(2027);
    final cleaned = analyzer.clean([
      TrackPoint(time: base, lat: 47.3, lon: 13.3, accuracy: 5),
      TrackPoint(time: base.add(const Duration(seconds: 1)), lat: 47.3, lon: 13.3, accuracy: 40),
    ]);
    expect(cleaned.length, 1);
  });

  test('a long GPS gap at one spot counts as standing still (GPS off to save battery)', () {
    final base = DateTime.utc(2027, 1, 15, 10);
    final hut = geo.huts.firstWhere((h) => h.name == 'Birkhahnalm').position;
    final pts = [
      for (var s = 0; s < 5; s++)
        TrackPoint(time: base.add(Duration(seconds: s)), lat: hut.lat, lon: hut.lon, gpsAlt: 1500),
      // 40 minutes without fixes, then the GPS comes back at the same place.
      for (var s = 0; s < 5; s++)
        TrackPoint(time: base.add(Duration(minutes: 40, seconds: s)), lat: hut.lat, lon: hut.lon, gpsAlt: 1500),
    ];
    final d = analyzer.analyze(pts);
    expect(d.segments.map((s) => s.type), [SegmentType.hut]);
    expect(d.segments.single.duration.inMinutes, 40);
  });

  group('descentM: every descent in a run counts', () {
    test('straight down: the same as top minus bottom', () {
      expect(DayAnalyzer.descentM([2000, 1950, 1900, 1800]), 200);
    });

    test('down, a short climb, down again: both descents count', () {
      // 2000 -> 1900, up 20 m to 1920, down to 1800: 100 + 120.
      expect(DayAnalyzer.descentM([2000, 1950, 1900, 1910, 1920, 1880, 1800]), 220);
    });

    test('wobbles under 3 m are noise', () {
      expect(DayAnalyzer.descentM([2000, 1990, 1992, 1989, 1991, 1980]), 20);
    });

    test('missing altitudes are skipped; nothing known is 0', () {
      expect(DayAnalyzer.descentM([2000, null, 1950, null]), 50);
      expect(DayAnalyzer.descentM([null, null]), 0);
      expect(DayAnalyzer.descentM([1800, 1850]), 0, reason: 'only up');
    });

    test('test day: never less than top minus bottom', () {
      for (final r in day.runs) {
        final net = day.altitude[r.firstIndex]! - day.altitude[r.lastIndex]!;
        expect(r.verticalM, greaterThanOrEqualTo(net - 0.001));
      }
    });
  });

  group('breaks in the recording', () {
    test('no run across a break (stopped, moved elsewhere, started again)', () {
      final base = DateTime.utc(2027, 1, 5, 10);
      // 5 minutes straight down at 10 m/s, 1 m lower per second...
      List<TrackPoint> descent(DateTime from, double lat0, double alt0) => [
            for (var i = 0; i < 300; i++)
              TrackPoint(
                  time: from.add(Duration(seconds: i)),
                  lat: lat0 - i * 10 / 111320,
                  lon: 13.10,
                  gpsAlt: alt0 - i,
                  speed: 10,
                  accuracy: 5),
          ];
      // ...then the recording stopped for an hour, and 5 km further on another one.
      final pts = [
        ...descent(base, 47.20, 2000),
        ...descent(base.add(const Duration(hours: 1)), 47.20 - 8000 / 111320, 1700),
      ];
      final d = DayAnalyzer(geo).analyze(pts);
      expect(d.stats.runs, 2);
      expect(d.stats.skiDistanceM, closeTo(6000, 100), reason: 'the 5 km in between is not skied');
    });
  });

  group('top speed on ordinary phones', () {
    final raw = parseGpx(File('$testdata/flachau-testdag.gpx').readAsStringSync());
    final truth = day.stats.topSpeedKmh;

    test('fixes good to 15 m (a normal phone on the mountain) still give a top speed', () {
      final rough = [
        for (final p in raw)
          TrackPoint(time: p.time, lat: p.lat, lon: p.lon, gpsAlt: p.gpsAlt, speed: p.speed, accuracy: 15),
      ];
      expect(DayAnalyzer(geo).analyze(rough).stats.topSpeedKmh, closeTo(truth, 4));
    });

    test('the top speed is held for 2 s, not 3', () {
      final base = DateTime.utc(2027, 1, 5, 10);
      // Down at 10 m/s, with 2 seconds at 20 m/s (72 km/h) in the middle.
      final speeds = [for (var i = 0; i < 120; i++) i == 60 || i == 61 ? 20.0 : 10.0];
      var lat = 47.20;
      final pts = <TrackPoint>[];
      for (final (i, v) in speeds.indexed) {
        lat -= v / 111320;
        pts.add(TrackPoint(
            time: base.add(Duration(seconds: i)), lat: lat, lon: 13.10, gpsAlt: 2000.0 - i, speed: v, accuracy: 5));
      }
      expect(DayAnalyzer(geo).analyze(pts).stats.topSpeedKmh, closeTo(72, 0.1));
      // A single fast fix is a spike, not a top speed.
      final spike = [for (final (i, p) in pts.indexed) i == 61
          ? TrackPoint(time: p.time, lat: p.lat, lon: p.lon, gpsAlt: p.gpsAlt, speed: 10, accuracy: 5) : p];
      expect(DayAnalyzer(geo).analyze(spike).stats.topSpeedKmh, closeTo(36, 0.1));
    });

    test('a fix every 2 s still gives a top speed', () {
      final sparse = [for (final (i, p) in raw.indexed) if (i.isEven) p];
      expect(DayAnalyzer(geo).analyze(sparse).stats.topSpeedKmh, closeTo(truth, 6));
    });
  });

  group('lifts the map does not know', () {
    test('up 300 m and straight down again: only the way down is skied', () {
      final base = DateTime.utc(2027, 1, 5, 10);
      // 600 s up a lift that is not in the package (3 m/s, 0.5 m up per s),
      // then 150 s down at 12 m/s without stopping at the top.
      final pts = [
        for (var i = 0; i < 600; i++)
          TrackPoint(time: base.add(Duration(seconds: i)), lat: 47.10 + i * 3 / 111320, lon: 13.10,
              gpsAlt: 1500.0 + i * 0.5, speed: 3, accuracy: 5),
        for (var i = 1; i <= 150; i++)
          TrackPoint(time: base.add(Duration(seconds: 600 + i)), lat: 47.10 + (1800 - i * 12) / 111320,
              lon: 13.1005, gpsAlt: 1800.0 - i * 2, speed: 12, accuracy: 5),
      ];
      final d = DayAnalyzer(geo).analyze(pts);
      expect(d.stats.runs, 1);
      expect(d.stats.skiDistanceM, closeTo(1800, 100), reason: 'not the 1.8 km up as well');
    });
  });

  group('days recorded by older versions', () {
    test('no usable fixes on the lifts (network location): still every run and piste time', () {
      final raw = parseGpx(File('$testdata/flachau-testdag.gpx').readAsStringSync());
      final lifts = day.lifts.toList();
      bool onLift(TrackPoint p) => lifts.any((l) => !p.time.isBefore(l.start) && !p.time.isAfter(l.end));
      final old = [
        for (final p in raw)
          onLift(p) ? TrackPoint(time: p.time, lat: p.lat, lon: p.lon, gpsAlt: p.gpsAlt, accuracy: 80) : p,
      ];
      final d = DayAnalyzer(geo).analyze(old);
      expect(d.stats.runs, day.stats.runs, reason: 'version 1.2.4 found 5 of 13');
      expect(pisteEffortsPerRun(d, geo).expand((e) => e).length,
          pisteEffortsPerRun(day, geo).expand((e) => e).length);
    });
  });
}
