import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/local/database.dart';
import 'analysis/area_geo.dart';
import 'analysis/day_analysis.dart';
import 'analysis/piste_efforts.dart';
import 'analysis/track_point.dart';
import 'location/gps_profile.dart';
import 'location/location_source.dart';
import 'location/profile_selector.dart';
import 'sensors/sensors.dart';

enum RecorderState { idle, recording, paused }

/// Records a ski day: stores fixes, adapts the GPS and keeps the analysis fresh.
class Recorder extends ChangeNotifier {
  Recorder({
    required this.db,
    this.barometer,
    this.motion,
    this.analysisEvery = const Duration(seconds: 30),
    this.flushEvery = 20,
  });

  /// Called after the run summaries of a recording were stored (outbox hook).
  void Function(int recordingId)? onRunsSaved;

  final AppDatabase db;
  final BarometerAltitude? barometer;
  final MotionWatcher? motion;
  final Duration analysisEvery;
  final int flushEvery;

  RecorderState state = RecorderState.idle;
  BatteryMode batteryMode = BatteryMode.normaal;

  int? recordingId;
  String? areaId;
  AreaGeo? geo;
  LocationSource? _source;
  StreamSubscription<TrackPoint>? _sub;
  ProfileSelector? _selector;
  GpsProfile profile = GpsProfile.run;

  /// All fixes of this recording (for the analysis and the trail on the map).
  final List<TrackPoint> points = [];
  final List<(TrackPoint, String?)> _unsaved = [];

  DayAnalysis? analysis;
  bool _analysisDirty = false;
  Future<void>? _analysing;
  Timer? _analysisTimer;

  Duration _accumulated = Duration.zero;
  DateTime? _activeSince;

  /// A test ride: all distance counts, not only descents (recording source 'test').
  bool testRide = false;

  /// Set when a replay has played to the end.
  bool replayFinished = false;

  String? error;

  bool get isReplay => _source?.isReplay ?? false;

  /// When the recording was last started or resumed; null when not recording.
  DateTime? get activeSince => _activeSince;

  TrackPoint? get lastPoint => points.lastOrNull;

  /// Current speed. Standing still brings no new fixes (distance filter), so
  /// an old last fix means 0 rather than the speed you had back then.
  double get speedKmh {
    final p = lastPoint;
    // When the fix came in, not its own time stamp: some phones deliver fixes
    // late or with a clock that is off, which showed 0 km/h while skiing.
    final at = _lastFixAt ?? p?.time;
    if (p == null || at == null || DateTime.now().difference(at) > const Duration(seconds: 15)) return 0;
    return (_selector?.speedMs ?? 0) * 3.6;
  }

  /// When the last fix arrived (wall clock).
  DateTime? _lastFixAt;

  /// Recording time. A replay runs faster than real time, so there it is
  /// the time covered by the track.
  Duration get elapsed {
    if (isReplay && points.length > 1) return points.last.time.difference(points.first.time);
    return _accumulated + (_activeSince == null ? Duration.zero : DateTime.now().difference(_activeSince!));
  }

  DayStats get stats => analysis?.stats ?? DayStats.empty;

  /// The piste under you while skiing, else null.
  PisteLine? get currentPiste {
    final p = lastPoint;
    if (p == null || profile != GpsProfile.run) return null;
    return geo?.nearestPiste(p.lon, p.lat);
  }

  /// The lift you are on, else null.
  LiftLine? get currentLift {
    final p = lastPoint;
    final g = geo;
    if (p == null || g == null || profile != GpsProfile.lift) return null;
    LiftLine? best;
    var bestD = 30.0;
    for (final l in g.lifts) {
      if (!l.line.near(p.lon, p.lat, 30)) continue;
      final d = l.line.project(p.lon, p.lat).distanceM;
      if (d < bestD) {
        bestD = d;
        best = l;
      }
    }
    return best;
  }

  /// Starts a new recording.
  Future<void> start({
    required String areaId,
    required AreaGeo geo,
    required LocationSource source,
    bool testRide = false,
  }) async {
    if (state != RecorderState.idle) await stop();
    this.areaId = areaId;
    this.testRide = testRide;
    this.geo = geo;
    points.clear();
    analysis = null;
    replayFinished = false;
    error = null;
    _accumulated = Duration.zero;
    final kind = source.isReplay ? 'replay' : (testRide ? sourceTestRide : 'gps');
    final now = DateTime.now();
    // Stopped earlier today? Then this is the same ski day: go on with it.
    final today = source.isReplay ? null : await _joinDay(areaId, kind, now);
    if (today != null) {
      recordingId = today.id;
      await db.reopenRecording(today.id);
      points.addAll(await db.pointsOf(today.id));
      _accumulated = _activeTime;
    } else {
      recordingId = await db.startRecording(
        clientId: const Uuid().v4(),
        areaId: areaId,
        source: kind,
        at: now.toUtc(),
      );
    }
    _begin(source);
    if (today != null) _scheduleAnalysis(immediately: true);
  }

  /// Recording time of a day spread over several recordings.
  Duration _activeTime = Duration.zero;

  /// Merges the recordings of [areaId] and [kind] on the day of [day] into the
  /// first one and returns it, or null when there are none. The runs of the
  /// merged ones leave the group via the outbox; the next analysis sends the
  /// runs of the whole day again.
  Future<Recording?> _joinDay(String areaId, String kind, DateTime day) async {
    final recs = await db.recordingsOfDay(areaId, kind, day);
    if (recs.isEmpty) return null;
    var active = Duration.zero;
    for (final r in recs) {
      final pts = await db.pointsOf(r.id);
      final end = r.endedAtMs ?? pts.lastOrNull?.time.millisecondsSinceEpoch ?? r.startedAtMs;
      active += Duration(milliseconds: math.max(0, end - r.startedAtMs));
    }
    _activeTime = active;
    final keep = recs.first;
    final others = [for (final r in recs.skip(1)) r.id];
    for (final id in others) {
      await db.saveRuns(id, const []);
      onRunsSaved?.call(id);
    }
    await db.mergeRecordings(keep.id, others);
    return db.recordingById(keep.id);
  }

  /// Loads a recording that was open when the app stopped (killed, crash), as
  /// paused. See [canAutoResume].
  Future<bool> restoreOpen(FutureOr<AreaGeo?> Function(String areaId) geoFor) async {
    final open = await db.openRecording();
    if (open == null) return false;
    _restored = open;
    recordingId = open.id;
    areaId = open.areaId;
    testRide = open.source == sourceTestRide;
    geo = await geoFor(open.areaId);
    points
      ..clear()
      ..addAll(await db.pointsOf(open.id));
    _accumulated = points.length < 2 ? Duration.zero : points.last.time.difference(points.first.time);
    state = RecorderState.paused;
    _scheduleAnalysis(immediately: true);
    notifyListeners();
    return true;
  }

  Recording? _restored;

  /// A restored recording goes on by itself with the real GPS when it was a
  /// GPS recording (not a replay) of today. An older one stays paused: it
  /// would otherwise glue two days together.
  bool canAutoResume({DateTime? now}) {
    final r = _restored;
    if (r == null || state != RecorderState.paused || r.id != recordingId) return false;
    if (r.source == 'replay') return false;
    final today = (now ?? DateTime.now()).toLocal();
    final started = DateTime.fromMillisecondsSinceEpoch(r.startedAtMs, isUtc: true).toLocal();
    return started.year == today.year && started.month == today.month && started.day == today.day;
  }

  /// Deletes a finished day: points and runs on the phone, and its runs in the
  /// group (removed via the outbox). Not while it is still being recorded.
  Future<bool> deleteRecording(int id) async {
    if (id == recordingId && state != RecorderState.idle) return false;
    await db.saveRuns(id, const []);
    onRunsSaved?.call(id);
    await db.deleteRecording(id);
    if (id == recordingId) {
      recordingId = null;
      areaId = null;
      points.clear();
      analysis = null;
      _accumulated = Duration.zero;
      notifyListeners();
    }
    return true;
  }

  /// Deletes a day of one or more recordings; false (and nothing deleted)
  /// when one of them is still being recorded.
  Future<bool> deleteDay(List<int> ids) async {
    if (state != RecorderState.idle && ids.contains(recordingId)) return false;
    for (final id in ids) {
      await deleteRecording(id);
    }
    return true;
  }

  /// Shows the most recent finished recording (the day screen after a restart).
  Future<void> showLatest(Future<AreaGeo?> Function(String areaId) geoFor) async {
    if (state != RecorderState.idle) return;
    final latest = await db.latestRecording();
    if (latest == null) return;
    // Older versions made a new recording after every stop: one day again.
    final last = latest.source == 'replay'
        ? latest
        : await _joinDay(latest.areaId, latest.source,
                DateTime.fromMillisecondsSinceEpoch(latest.startedAtMs)) ??
            latest;
    recordingId = last.id;
    areaId = last.areaId;
    testRide = last.source == sourceTestRide;
    geo = await geoFor(last.areaId);
    points
      ..clear()
      ..addAll(await db.pointsOf(last.id));
    _accumulated = last.id == latest.id
        ? Duration(milliseconds: (last.endedAtMs ?? last.startedAtMs) - last.startedAtMs)
        : _activeTime;
    await _runAnalysis();
    notifyListeners();
  }

  /// Picks up a paused (or restored) recording with a new source.
  Future<void> resume(LocationSource source) async {
    if (state != RecorderState.paused) return;
    _begin(source);
  }

  void _begin(LocationSource source) {
    _source = source;
    _selector = ProfileSelector(geo);
    profile = GpsProfile.run;
    barometer?.start();
    state = RecorderState.recording;
    _activeSince = DateTime.now();
    _sub = source.start(gpsRequestFor(profile, batteryMode)).listen(
      _onPoint,
      onError: (Object e) {
        error = 'GPS-fout: $e';
        notifyListeners();
      },
      onDone: () {
        // A replay that played to the end.
        if (source.isReplay && state == RecorderState.recording) {
          replayFinished = true;
          stop();
        }
      },
    );
    _analysisTimer?.cancel();
    _analysisTimer = Timer.periodic(analysisEvery, (_) => _scheduleAnalysis());
    _lastFixAt = DateTime.now();
    _watchdog?.cancel();
    if (!source.isReplay) _watchdog = Timer.periodic(const Duration(seconds: 30), (_) => _checkGps());
    notifyListeners();
  }

  Timer? _watchdog;

  /// No fix for longer than the GPS was asked for: the location stream died
  /// (provider stopped, error, Android killed it). Start it again.
  @visibleForTesting
  static Duration gpsSilenceLimit(GpsProfile p) =>
      p == GpsProfile.still ? const Duration(minutes: 3) : const Duration(minutes: 2);

  void _checkGps({DateTime? now}) {
    final source = _source;
    if (state != RecorderState.recording || source == null) return;
    final silent = (now ?? DateTime.now()).difference(_lastFixAt ?? DateTime.now());
    if (silent < gpsSilenceLimit(profile)) return;
    _lastFixAt = now ?? DateTime.now();
    gpsRestarts++;
    unawaited(_restartGps(source));
  }

  /// How often the GPS had to be started again (shown in the dev options).
  int gpsRestarts = 0;

  Future<void> _restartGps(LocationSource source) async {
    final old = _sub;
    _sub = null;
    await old?.cancel();
    await source.stop();
    if (_source != source || state != RecorderState.recording) return;
    _sub = source.start(gpsRequestFor(profile, batteryMode)).listen(
      _onPoint,
      onError: (Object e) {
        error = 'GPS-fout: $e';
        notifyListeners();
      },
    );
  }

  /// For tests: run the GPS check as if it is [now].
  @visibleForTesting
  void checkGpsAt(DateTime now) => _checkGps(now: now);

  void _onPoint(TrackPoint raw) {
    // A cached fix older than the last one (the provider hands out an old
    // position after a change of settings) is not where you are now.
    // A clock that jumps back further is a phone clock change: keep those.
    final last = points.lastOrNull;
    if (last != null &&
        !raw.time.isAfter(last.time) &&
        last.time.difference(raw.time) < const Duration(minutes: 2)) {
      return;
    }
    _lastFixAt = DateTime.now();
    final baroAlt = barometer?.altitudeFor(gpsAlt: raw.gpsAlt, accuracy: raw.accuracy);
    final p = baroAlt == null ? raw : raw.copyWith(baroAlt: baroAlt);
    points.add(p);
    _unsaved.add((p, profile.name));
    // A fix came in: an earlier GPS error is over.
    error = null;
    _analysisDirty = true;

    final next = _selector!.add(p);
    if (next != profile) _setProfile(next);
    if (_unsaved.length >= flushEvery) unawaited(_flush());
    notifyListeners();
  }

  void _setProfile(GpsProfile next) {
    profile = next;
    unawaited(_source?.update(gpsRequestFor(next, batteryMode)));
    if (next == GpsProfile.still) {
      motion?.start(() {
        final woke = _selector?.wake();
        if (woke != null && woke != profile) _setProfile(woke);
      });
    } else {
      motion?.stop();
    }
  }

  void setBatteryMode(BatteryMode mode) {
    batteryMode = mode;
    if (state == RecorderState.recording) {
      unawaited(_source?.update(gpsRequestFor(profile, mode)));
    }
    notifyListeners();
  }

  Future<void> _flush() async {
    final id = recordingId;
    if (id == null || _unsaved.isEmpty) return;
    final batch = List.of(_unsaved);
    _unsaved.clear();
    await db.addPoints(id, batch);
  }

  Future<void> pause() async {
    if (state != RecorderState.recording) return;
    await _halt();
    state = RecorderState.paused;
    notifyListeners();
  }

  Future<void> stop() async {
    if (state == RecorderState.idle) return;
    await _halt();
    final id = recordingId;
    if (id != null) await db.endRecording(id, DateTime.now().toUtc());
    await _runAnalysis();
    // An analysis already running used the points from before: run it once
    // more, or the last fixes (maybe the last run) would be missing.
    if (_analysisDirty) await _runAnalysis();
    state = RecorderState.idle;
    notifyListeners();
  }

  Future<void> _halt() async {
    _analysisTimer?.cancel();
    _analysisTimer = null;
    _watchdog?.cancel();
    _watchdog = null;
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
    await _source?.stop();
    _source = null;
    motion?.stop();
    barometer?.stop();
    if (_activeSince != null) {
      _accumulated += DateTime.now().difference(_activeSince!);
      _activeSince = null;
    }
    await _flush();
  }

  void _scheduleAnalysis({bool immediately = false}) {
    if (!immediately && !_analysisDirty) return;
    unawaited(_runAnalysis());
  }

  /// Runs the analysis, or waits for the one already running.
  Future<void> _runAnalysis() {
    return _analysing ??= _analyseOnce().whenComplete(() => _analysing = null);
  }

  Future<void> _analyseOnce() async {
    final g = geo;
    final id = recordingId;
    if (g == null || id == null || points.isEmpty) return;
    _analysisDirty = false;
    {
      final (result, efforts) = await compute(_analyse, (g, List.of(points), testRide));
      analysis = result;
      await _saveRuns(id, result, efforts);
      onRunsSaved?.call(id);
      notifyListeners();
    }
  }

  /// Version of the analysis rules. Raise it when they change: at the next
  /// start every stored day is analysed again ([reanalyseStored]).
  /// 2: top speed held 2 s, ordinary phones, unknown lifts, breaks (2026-12-14).
  static const analysisVersion = 2;

  /// Analyses every finished day again with the current rules and stores the
  /// runs; changed runs go to the group via the outbox. Days of an area that
  /// is not on this phone are skipped. Returns how many days were done.
  Future<int> reanalyseStored(FutureOr<AreaGeo?> Function(String areaId) geoFor) async {
    var done = 0;
    for (final rec in await db.allRecordings()) {
      if (rec.id == recordingId) continue; // analysed already when it was loaded
      final g = await geoFor(rec.areaId);
      if (g == null) continue;
      final pts = await db.pointsOf(rec.id);
      if (pts.isEmpty) continue;
      final (result, efforts) = await compute(_analyse, (g, pts, rec.source == sourceTestRide));
      await _saveRuns(rec.id, result, efforts);
      onRunsSaved?.call(rec.id);
      done++;
    }
    return done;
  }

  Future<void> _saveRuns(int id, DayAnalysis result, List<List<PisteEffort>> efforts) => db.saveRuns(id, [
        for (final (i, r) in result.runs.indexed)
          RunsCompanion.insert(
            clientId: const Uuid().v4(),
            recordingId: id,
            startedAtMs: r.start.millisecondsSinceEpoch,
            endedAtMs: r.end.millisecondsSinceEpoch,
            piste: Value(r.pistes.isEmpty ? null : r.pistes.first),
            pisteClass: Value(r.pisteClass),
            distanceM: r.distanceM,
            verticalM: r.verticalM,
            topSpeedKmh: r.topSpeedKmh,
            efforts: Value(jsonEncode([for (final e in efforts[i]) e.toJson()])),
          ),
      ]);

  /// For tests: run the analysis now and wait for it.
  @visibleForTesting
  Future<void> analyseNow() => _runAnalysis();

  @override
  void dispose() {
    _analysisTimer?.cancel();
    _watchdog?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}

/// The `source` of a recording made as a test ride.
const sourceTestRide = 'test';

/// Analyses stored points again (a day from the history), off the UI thread.
Future<DayAnalysis> analyseTrack(AreaGeo geo, List<TrackPoint> points, {bool testRide = false}) async =>
    (await compute(_analyse, (geo, points, testRide))).$1;

(DayAnalysis, List<List<PisteEffort>>) _analyse((AreaGeo, List<TrackPoint>, bool) input) {
  final settings = input.$3 ? const AnalysisSettings.testRide() : const AnalysisSettings();
  final day = DayAnalyzer(input.$1, settings: settings).analyze(input.$2);
  return (day, pisteEffortsPerRun(day, input.$1));
}
