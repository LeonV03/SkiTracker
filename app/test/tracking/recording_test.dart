import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/tracking/analysis/area_geo.dart';
import 'package:skitracker/tracking/analysis/geo.dart';
import 'package:skitracker/tracking/analysis/gpx.dart';
import 'package:skitracker/tracking/analysis/track_point.dart';
import 'package:skitracker/tracking/location/gps_profile.dart';
import 'package:skitracker/tracking/location/location_source.dart';
import 'package:skitracker/tracking/location/profile_selector.dart';
import 'package:skitracker/tracking/location/replay_source.dart';
import 'package:skitracker/tracking/recorder.dart';
import 'package:skitracker/tracking/sensors/sensors.dart';

import '../analysis/day_analysis_test.dart' show loadGeo, expectedOf;

void main() {
  final geo = loadGeo();
  final day = parseGpx(File('../testdata/flachau-testdag.gpx').readAsStringSync());

  group('GPS profiles (docs/BATTERIJ.md)', () {
    test('table per battery mode', () {
      expect(gpsRequestFor(GpsProfile.run, BatteryMode.normaal).interval.inSeconds, 1);
      expect(gpsRequestFor(GpsProfile.run, BatteryMode.zuinig).interval.inSeconds, 2);
      expect(gpsRequestFor(GpsProfile.lift, BatteryMode.normaal).interval.inSeconds, 5);
      expect(gpsRequestFor(GpsProfile.lift, BatteryMode.zuinig).interval.inSeconds, 10);
      expect(gpsRequestFor(GpsProfile.lift, BatteryMode.precies).interval.inSeconds, 2);
      expect(gpsRequestFor(GpsProfile.slow, BatteryMode.normaal).interval.inSeconds, 10);
      expect(gpsRequestFor(GpsProfile.run, BatteryMode.normaal).distanceFilterM, 0);
      expect(gpsRequestFor(GpsProfile.lift, BatteryMode.normaal).distanceFilterM, 10);
    });

    test('selector follows the test day: lift, run and still', () {
      // Each call feeds the day up to that time into a fresh selector.
      expect(ProfileSelectorProbe(geo, day).at('08:20:00'), GpsProfile.lift, reason: 'on starjet 1');
      expect(ProfileSelectorProbe(geo, day).at('08:24:30'), GpsProfile.run, reason: 'skiing down');
      expect(ProfileSelectorProbe(geo, day).at('10:40:00'), GpsProfile.still, reason: 'lunch in the hut');
    });

    test('accelerometer wakes the GPS from still', () {
      final s = ProfileSelector(geo);
      final base = DateTime.utc(2027);
      for (var i = 0; i < 200; i++) {
        s.add(TrackPoint(time: base.add(Duration(seconds: i)), lat: 47.33, lon: 13.35));
      }
      expect(s.profile, GpsProfile.still);
      expect(s.wake(), GpsProfile.slow);
    });

    test('a network fix far from the last one wakes the GPS from still (no accelerometer)', () {
      final s = ProfileSelector(geo);
      final base = DateTime.utc(2027);
      for (var i = 0; i < 200; i++) {
        s.add(TrackPoint(time: base.add(Duration(seconds: i)), lat: 47.33, lon: 13.35, speed: 0));
      }
      expect(s.profile, GpsProfile.still);
      // Jitter within the accuracy keeps it still.
      s.add(TrackPoint(time: base.add(const Duration(seconds: 260)), lat: 47.3302, lon: 13.35, speed: 0, accuracy: 40));
      expect(s.profile, GpsProfile.still);
      // A minute later 800 m further (driving off), speed not reported.
      s.add(TrackPoint(time: base.add(const Duration(seconds: 320)), lat: 47.3374, lon: 13.35, speed: 0, accuracy: 40));
      // 800 m in a minute: straight to the 1 s GPS.
      expect(s.profile, GpsProfile.run);
    });

    test('fixes without a measured speed (0) still count as moving fast', () {
      final s = ProfileSelector(geo);
      final base = DateTime.utc(2027);
      for (var i = 0; i < 30; i++) {
        // 17 m per second north (~60 km/h); the device reports speed 0.
        s.add(TrackPoint(time: base.add(Duration(seconds: i)), lat: 47.30 + i * 0.000153, lon: 13.39, speed: 0));
      }
      expect(s.profile, GpsProfile.run);
      expect(s.speedMs * 3.6, closeTo(61, 3));
    });

    test('lift and slow use the real GPS, less often (no coarse network fixes)', () {
      expect(gpsRequestFor(GpsProfile.lift, BatteryMode.normaal).accuracy, GpsAccuracy.high);
      expect(gpsRequestFor(GpsProfile.slow, BatteryMode.normaal).accuracy, GpsAccuracy.high);
    });

    test('off the lift at the top: the ride ends with the next fix', () {
      final lift = geo.lifts.firstWhere((l) => l.line.coords.length == 2 && l.line.lengthM > 800);
      final a = lift.line.first, b = lift.line.last;
      LonLat at(double f) => LonLat(a.lon + (b.lon - a.lon) * f, a.lat + (b.lat - a.lat) * f);
      final s = ProfileSelector(geo);
      final base = DateTime.utc(2027, 1, 5, 10);
      final steps = (lift.line.lengthM / 25).floor(); // 5 m/s, a fix every 5 s
      for (var i = 0; i <= steps; i++) {
        final p = at(i / steps);
        s.add(TrackPoint(time: base.add(Duration(seconds: i * 5)), lat: p.lat, lon: p.lon, gpsAlt: 1000.0 + i, accuracy: 5));
      }
      expect(s.profile, GpsProfile.lift);
      // Standing at the top station, a fix 5 s later.
      final top = at(1);
      s.add(TrackPoint(time: base.add(Duration(seconds: steps * 5 + 5)), lat: top.lat, lon: top.lon, gpsAlt: 1000.0 + steps, accuracy: 5));
      expect(s.profile, isNot(GpsProfile.lift));
    });

    test('a jump within the accuracy is no speed', () {
      final s = ProfileSelector(geo);
      final base = DateTime.utc(2027);
      s.add(TrackPoint(time: base, lat: 47.33, lon: 13.35, accuracy: 30));
      // 20 m in 1 s would be 72 km/h, but the fixes are only good to 30 m.
      s.add(TrackPoint(time: base.add(const Duration(seconds: 1)), lat: 47.33018, lon: 13.35, accuracy: 30));
      expect(s.speedMs, 0);
    });

    test('still: GPS every 30 s, no distance filter (no network location that never wakes up)', () {
      final r = gpsRequestFor(GpsProfile.still, BatteryMode.normaal);
      expect(r.accuracy, GpsAccuracy.high);
      expect(r.interval.inSeconds, 30);
      expect(r.distanceFilterM, 0);
    });

    test('after lunch the GPS alone notices you ski again (no accelerometer)', () {
      final s = ProfileSelector(geo);
      final base = DateTime.utc(2027);
      for (var i = 0; i < 200; i++) {
        s.add(TrackPoint(time: base.add(Duration(seconds: i)), lat: 47.33, lon: 13.35, accuracy: 8));
      }
      expect(s.profile, GpsProfile.still);
      // The next 30 s fix, 300 m further down the slope.
      s.add(TrackPoint(time: base.add(const Duration(seconds: 230)), lat: 47.3327, lon: 13.35, accuracy: 8));
      expect(s.profile, isNot(GpsProfile.still));
    });

    test('a phone that reports 1 km/h at 60 km/h: the displacement wins', () {
      final s = ProfileSelector(geo);
      final base = DateTime.utc(2027);
      for (var i = 0; i < 10; i++) {
        s.add(TrackPoint(
            time: base.add(Duration(seconds: i)), lat: 47.30 + i * 0.00015, lon: 13.39, speed: 0.3, accuracy: 8));
      }
      expect(s.speedMs * 3.6, closeTo(60, 3));
      // A sound device speed is used as it is.
      final t = ProfileSelector(geo);
      for (var i = 0; i < 10; i++) {
        t.add(TrackPoint(
            time: base.add(Duration(seconds: i)), lat: 47.30 + i * 0.00015, lon: 13.39, speed: 17.5, accuracy: 8));
      }
      expect(t.speedMs, 17.5);
    });
  });

  group('test ride', () {
    // A flat drive of 10 minutes at 130 km/h, ending where it began in height.
    final base = DateTime.utc(2027, 1, 5, 9);
    final drive = [
      for (var i = 0; i < 600; i++)
        TrackPoint(
          time: base.add(Duration(seconds: i)),
          lat: 52.0 + i * 36.1 / 111320, // ~36 m per second
          lon: 5.0,
          gpsAlt: 10,
          speed: 36.1,
          accuracy: 5,
        ),
    ];

    test('a ski day ignores a flat drive', () async {
      final day = await analyseTrack(geo, drive);
      expect(day.stats.runs, 0);
    });

    test('a test ride counts all distance, also above 120 km/h', () async {
      final day = await analyseTrack(geo, drive, testRide: true);
      expect(day.stats.runs, 1);
      expect(day.stats.skiDistanceM, closeTo(21600, 300));
      expect(day.stats.verticalDownM, 0);
    });

    test('stopping while an analysis runs still analyses the last fixes', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final r = Recorder(db: db);
      final source = _ControlledSource();
      await r.start(areaId: 'x', geo: geo, source: source, testRide: true);
      // First half of the drive, and an analysis that is still busy...
      drive.take(300).forEach(source.add);
      await Future<void>.delayed(Duration.zero);
      final busy = r.analyseNow();
      // ...while the second half comes in and you press stop.
      drive.skip(300).forEach(source.add);
      await Future<void>.delayed(Duration.zero);
      await r.stop();
      await busy;
      expect(r.analysis!.points.length, drive.length);
      expect(r.stats.skiDistanceM, closeTo(21600, 300));
    });

    test('the recorder stores a test ride and remembers it after a restart', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final r = Recorder(db: db);
      await r.start(areaId: 'x', geo: geo, source: _ListSource(drive), testRide: true);
      await Future<void>.delayed(Duration.zero);
      await r.stop();
      expect(r.points.length, drive.length);
      expect((await db.latestRecording())!.source, sourceTestRide);
      expect((await db.runsOf(r.recordingId!)).length, 1);

      final again = Recorder(db: db);
      await again.showLatest((_) async => geo);
      expect(again.testRide, isTrue);
      expect(again.stats.runs, 1);
    });
  });

  group('barometer', () {
    test('pressure to altitude (standard atmosphere)', () {
      expect(BarometerAltitude.pressureToAltitude(1013.25), closeTo(0, 0.01));
      expect(BarometerAltitude.pressureToAltitude(850), closeTo(1457, 5));
    });

    test('follows the shape of the barometer, offset from the GPS', () {
      final b = BarometerAltitude()..debugSetPressure(850);
      // Not trusted until the sensor itself has shown a height change.
      expect(b.altitudeFor(gpsAlt: 1500, accuracy: 5), isNull);
      b.debugSetPressure(845); // ~50 m higher
      final up = b.altitudeFor(gpsAlt: 1560, accuracy: 5)!;
      expect(b.hasMoved, isTrue);
      final rise = BarometerAltitude.pressureToAltitude(845) - BarometerAltitude.pressureToAltitude(850);
      // Shape from the barometer, offset (slowly) from the GPS.
      expect(up, closeTo(1500 + rise + 0.02 * (1560 - 1500 - rise), 2));
    });

    test('a stuck barometer (emulator: fixed 1013 hPa) is ignored', () {
      final b = BarometerAltitude()..debugSetPressure(1013.25);
      expect(b.altitudeFor(gpsAlt: 900, accuracy: 5), isNull);
      expect(b.altitudeFor(gpsAlt: 1400, accuracy: 5), isNull);
      expect(b.isStuck, isTrue);
      expect(b.hasMoved, isFalse);
    });
  });

  group('replay', () {
    test('plays a track shifted to now and honours the GPS interval', () async {
      final track = day.take(120).toList();
      final now = DateTime.utc(2030, 1, 1, 12);
      final replay = ReplayLocationSource(track, speed: 10000, clock: () => now);
      final got = await replay.start(gpsRequestFor(GpsProfile.lift, BatteryMode.normaal)).toList();
      expect(got.first.time, now);
      // Lift profile: one fix per 5 s at most.
      for (var i = 1; i < got.length; i++) {
        expect(got[i].time.difference(got[i - 1].time).inSeconds, greaterThanOrEqualTo(5));
      }
      expect(replay.finished, isTrue);
    });
  });

  group('recorder', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('replay of the test day: points stored, GPS adapts, runs saved', () async {
      final recorder = Recorder(db: db, analysisEvery: const Duration(hours: 1));
      final profiles = <GpsProfile>{};
      recorder.addListener(() => profiles.add(recorder.profile));
      final done = Completer<void>();
      recorder.addListener(() {
        if (recorder.replayFinished && recorder.state == RecorderState.idle && !done.isCompleted) {
          done.complete();
        }
      });

      await recorder.start(
        areaId: 'snow-space-salzburg',
        geo: geo,
        source: ReplayLocationSource(day, speed: 100000),
      );
      await done.future.timeout(const Duration(minutes: 2));

      expect(profiles, containsAll([GpsProfile.run, GpsProfile.lift, GpsProfile.still]));
      final stored = await db.pointsOf(recorder.recordingId!);
      // Fewer fixes than the 1 Hz source thanks to the adaptive GPS.
      expect(stored.length, lessThan(day.length * 0.7));
      expect(stored.length, recorder.points.length);

      // The analysis still finds every lift ride on the thinner data.
      final lifts = recorder.analysis!.lifts.map((l) => l.name!.toLowerCase()).toList();
      expect(lifts, expectedOf('lift').map((l) => (l['name'] as String).toLowerCase()).toList());
      final runs = await db.runsOf(recorder.recordingId!);
      expect(runs.length, expectedOf('run').length);
      expect(recorder.stats.hutVisits, 1);
      // Full piste descents are stored with their run, ready for the group.
      final efforts = [for (final r in runs) ...(jsonDecode(r.efforts) as List)];
      expect(efforts, isNotEmpty);
      expect((efforts.first as Map)['seconds'], isA<num>());
      expect((await db.latestRecording())!.endedAtMs, isNotNull);
    });

    test('stop and start again on the same day: one recording, one day', () async {
      final r = Recorder(db: db, analysisEvery: const Duration(hours: 1));
      final now = DateTime.now().toUtc();
      // The test day, shifted to now: first half, stop, second half.
      final shift = now.difference(day.first.time);
      final fixes = [
        for (final p in day)
          TrackPoint(time: p.time.add(shift), lat: p.lat, lon: p.lon, gpsAlt: p.gpsAlt,
              baroAlt: p.baroAlt, speed: p.speed, accuracy: p.accuracy),
      ];
      final half = fixes.length ~/ 2;
      await r.start(areaId: 'snow-space-salzburg', geo: geo, source: _ListSource(fixes.take(half).toList()));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await r.stop();
      final first = r.recordingId;
      final runsBefore = (await db.runsOf(first!)).length;

      await r.start(areaId: 'snow-space-salzburg', geo: geo, source: _ListSource(fixes.skip(half).toList()));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await r.stop();
      expect(r.recordingId, first, reason: 'goes on with the day');
      expect((await db.recordingSummaries()).length, 1);
      expect((await db.pointsOf(first)).length, r.points.length);
      expect((await db.runsOf(first)).length, greaterThan(runsBefore));
      expect(r.stats.runs, expectedOf('run').length);

      // A test ride on the same day stays apart.
      await r.start(areaId: 'snow-space-salzburg', geo: geo, source: _ListSource(const []), testRide: true);
      await r.stop();
      expect(r.recordingId, isNot(first));
    });

    test('older days stopped halfway are merged into one when shown again', () async {
      final at = DateTime.now().toUtc();
      final a = await db.startRecording(clientId: 'a', areaId: 'snow-space-salzburg', source: 'gps', at: at);
      await db.addPoints(a, [for (final p in day.take(1500)) (p, 'run')]);
      await db.endRecording(a, at.add(const Duration(hours: 1)));
      final b = await db.startRecording(
          clientId: 'b', areaId: 'snow-space-salzburg', source: 'gps', at: at.add(const Duration(minutes: 1)));
      await db.addPoints(b, [for (final p in day.skip(1500)) (p, 'run')]);
      await db.endRecording(b, at.add(const Duration(hours: 3)));
      await db.saveRuns(b, [
        RunsCompanion.insert(clientId: 'old', recordingId: b, startedAtMs: 1, endedAtMs: 2,
            distanceM: 1, verticalM: 1, topSpeedKmh: 1),
      ]);

      final sent = <int>[];
      final r = Recorder(db: db)..onRunsSaved = sent.add;
      await r.showLatest((_) async => geo);
      expect(r.recordingId, a);
      expect(sent, contains(b), reason: 'the runs of the merged recording leave the group');
      expect(await db.recordingById(b), isNull);
      expect((await db.pointsOf(a)).length, day.length);
      expect(r.stats.runs, expectedOf('run').length);
      expect((await db.recordingById(a))!.endedAtMs, at.add(const Duration(hours: 3)).millisecondsSinceEpoch);
    });

    test('speed shows when fixes arrive, also with a phone clock that is off', () async {
      final r = Recorder(db: db, analysisEvery: const Duration(hours: 1));
      final source = _ControlledSource();
      await r.start(areaId: 'x', geo: geo, source: source, testRide: true);
      // Fix time stamps 2 minutes behind the phone clock, 17 m/s.
      final t0 = DateTime.now().toUtc().subtract(const Duration(minutes: 2));
      for (var i = 0; i < 8; i++) {
        source.add(TrackPoint(time: t0.add(Duration(seconds: i)), lat: 52 + i * 17 / 111320, lon: 5, speed: 17, accuracy: 5));
      }
      await Future<void>.delayed(Duration.zero);
      expect(r.speedKmh, closeTo(61, 1));
      await r.stop();
    });

    test('a GPS that goes silent is started again', () async {
      final r = Recorder(db: db, analysisEvery: const Duration(hours: 1));
      final source = _CountingSource();
      await r.start(areaId: 'x', geo: geo, source: source);
      expect(source.starts, 1);
      r.checkGpsAt(DateTime.now().add(const Duration(seconds: 60)));
      await Future<void>.delayed(Duration.zero);
      expect(source.starts, 1, reason: 'a minute is still fine');
      r.checkGpsAt(DateTime.now().add(const Duration(minutes: 3)));
      await Future<void>.delayed(Duration.zero);
      expect(source.starts, 2);
      expect(r.gpsRestarts, 1);
      // Fixes from the new stream are recorded.
      source.add(TrackPoint(time: DateTime.now().toUtc(), lat: 47.3, lon: 13.4));
      await Future<void>.delayed(Duration.zero);
      expect(r.points, hasLength(1));
      await r.stop();
    });

    test('stored days are worked out again with new rules; changed runs go to the group', () async {
      // A day stored by an older version: one run with a top speed of 1 km/h.
      final old = await db.startRecording(clientId: 'old', areaId: 'snow-space-salzburg', source: 'gps', at: DateTime.utc(2027));
      await db.addPoints(old, [for (final p in day) (p, 'run')]);
      await db.endRecording(old, DateTime.utc(2027, 1, 1, 17));
      await db.saveRuns(old, [
        RunsCompanion.insert(clientId: 'stale', recordingId: old, startedAtMs: 1, endedAtMs: 2,
            distanceM: 1, verticalM: 1, topSpeedKmh: 1),
      ]);
      // A day in an area that is not on this phone stays as it is.
      final other = await db.startRecording(clientId: 'o', areaId: 'elsewhere', source: 'gps', at: DateTime.utc(2027, 2));
      await db.addPoints(other, [for (final p in day.take(100)) (p, 'run')]);

      final sent = <int>[];
      final r = Recorder(db: db)..onRunsSaved = sent.add;
      final done = await r.reanalyseStored((id) => id == 'snow-space-salzburg' ? geo : null);
      expect(done, 1);
      expect(sent, [old]);
      final runs = await db.runsOf(old);
      expect(runs.length, expectedOf('run').length);
      expect(runs.map((x) => x.topSpeedKmh).reduce((a, b) => a > b ? a : b), greaterThan(50));
    });

    test('restore picks up a recording that was not stopped', () async {
      final id = await db.startRecording(
          clientId: 'x', areaId: 'snow-space-salzburg', source: 'gps', at: DateTime.utc(2027));
      await db.addPoints(id, [for (final p in day.take(50)) (p, 'run')]);
      final recorder = Recorder(db: db);
      expect(await recorder.restoreOpen((_) => geo), isTrue);
      expect(recorder.state, RecorderState.paused);
      expect(recorder.points.length, 50);
      await recorder.analyseNow(); // let the analysis finish before the db closes
    });

    test('a restored GPS recording of today goes on by itself; older or replay does not', () async {
      final started = DateTime(2027, 1, 30, 9, 15);
      final id = await db.startRecording(
          clientId: 'auto', areaId: 'snow-space-salzburg', source: 'gps', at: started.toUtc());
      await db.addPoints(id, [for (final p in day.take(20)) (p, 'run')]);
      final recorder = Recorder(db: db);
      await recorder.restoreOpen((_) => geo);
      expect(recorder.canAutoResume(now: DateTime(2027, 1, 30, 13)), isTrue, reason: 'same day');
      expect(recorder.canAutoResume(now: DateTime(2027, 1, 31, 9)), isFalse, reason: 'the next morning');
      await recorder.analyseNow();

      await db.endRecording(id, started.toUtc());
      final replay = await db.startRecording(
          clientId: 'rp', areaId: 'snow-space-salzburg', source: 'replay', at: started.toUtc());
      await db.addPoints(replay, [for (final p in day.take(20)) (p, 'run')]);
      final again = Recorder(db: db);
      await again.restoreOpen((_) => geo);
      expect(again.canAutoResume(now: DateTime(2027, 1, 30, 13)), isFalse, reason: 'a replay');
      await again.analyseNow();
    });

    test('deleting a day: not while recording; afterwards gone and its runs sent away', () async {
      final id = await db.startRecording(
          clientId: 'd', areaId: 'snow-space-salzburg', source: 'gps', at: DateTime.utc(2027));
      await db.addPoints(id, [for (final p in day.take(1500)) (p, 'run')]);
      final recorder = Recorder(db: db);
      await recorder.restoreOpen((_) => geo);
      await recorder.analyseNow();
      expect(await db.runsOf(id), isNotEmpty);
      expect(await recorder.deleteRecording(id), isFalse, reason: 'still open (paused)');

      await recorder.stop();
      final sent = <int>[];
      recorder.onRunsSaved = sent.add;
      expect(await recorder.deleteRecording(id), isTrue);
      expect(sent, [id], reason: 'the outbox compares and removes the runs in the group');
      expect(await db.runsOf(id), isEmpty);
      expect(await db.pointsOf(id), isEmpty);
      expect(await db.recordingById(id), isNull);
      expect(recorder.analysis, isNull);
    });

    test('run client ids stay the same when the analysis runs again', () async {
      final id = await db.startRecording(
          clientId: 'y', areaId: 'snow-space-salzburg', source: 'gps', at: DateTime.utc(2027));
      await db.addPoints(id, [for (final p in day.take(1500)) (p, 'run')]);
      final recorder = Recorder(db: db);
      await recorder.restoreOpen((_) => geo);
      await recorder.analyseNow();
      final first = await db.runsOf(id);
      await recorder.analyseNow();
      final second = await db.runsOf(id);
      expect(first, isNotEmpty);
      expect(second.map((r) => r.clientId), first.map((r) => r.clientId));
    });
  });
}

/// Feeds the day up to a time into a fresh selector.
class ProfileSelectorProbe {
  ProfileSelectorProbe(this.geo, this.day);

  final AreaGeo geo;
  final List<TrackPoint> day;

  GpsProfile at(String hhmmss) {
    final s = ProfileSelector(geo);
    var last = s.profile;
    for (final p in day) {
      if (p.time.toIso8601String().substring(11, 19).compareTo(hhmmss) > 0) break;
      last = s.add(p);
    }
    return last;
  }
}

/// Plays fixes as if they came from the real GPS (not a replay).
class _ListSource implements LocationSource {
  _ListSource(this.fixes);

  final List<TrackPoint> fixes;

  @override
  bool get isReplay => false;

  @override
  Stream<TrackPoint> start(GpsRequest request) => Stream.fromIterable(fixes);

  @override
  Future<void> update(GpsRequest request) async {}

  @override
  Future<void> stop() async {}
}

/// A GPS that delivers fixes when the test says so.
class _ControlledSource implements LocationSource {
  final _out = StreamController<TrackPoint>();

  void add(TrackPoint p) => _out.add(p);

  @override
  bool get isReplay => false;

  @override
  Stream<TrackPoint> start(GpsRequest request) => _out.stream;

  @override
  Future<void> update(GpsRequest request) async {}

  @override
  Future<void> stop() async {}
}

/// A GPS that counts how often it was started; [add] goes to the last stream.
class _CountingSource implements LocationSource {
  int starts = 0;
  StreamController<TrackPoint>? _out;

  void add(TrackPoint p) => _out?.add(p);

  @override
  bool get isReplay => false;

  @override
  Stream<TrackPoint> start(GpsRequest request) {
    starts++;
    _out = StreamController<TrackPoint>();
    return _out!.stream;
  }

  @override
  Future<void> update(GpsRequest request) async {}

  @override
  Future<void> stop() async {
    await _out?.close();
  }
}
