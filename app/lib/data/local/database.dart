import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../tracking/analysis/track_point.dart';

part 'database.g.dart';

/// One recording session (usually a ski day).
class Recordings extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Random id, used later to deduplicate uploads (outbox).
  TextColumn get clientId => text().unique()();
  TextColumn get areaId => text()();
  IntColumn get startedAtMs => integer()();
  IntColumn get endedAtMs => integer().nullable()();

  /// gps or replay.
  TextColumn get source => text()();
}

/// Raw fixes. Never sent to the server (docs/ARCHITECTUUR.md).
@DataClassName('TrackPointRow')
@TableIndex(name: 'track_points_recording_time', columns: {#recordingId, #timeMs})
class TrackPoints extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get recordingId => integer().references(Recordings, #id, onDelete: KeyAction.cascade)();
  IntColumn get timeMs => integer()();
  RealColumn get lat => real()();
  RealColumn get lon => real()();
  RealColumn get gpsAlt => real().nullable()();
  RealColumn get baroAlt => real().nullable()();
  RealColumn get speed => real().nullable()();
  RealColumn get accuracy => real().nullable()();

  /// GPS profile at the time of the fix (run, lift, slow), for battery analysis.
  TextColumn get profile => text().nullable()();
}

/// Run summaries; these go to the group in phase 4.
class Runs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get clientId => text().unique()();
  IntColumn get recordingId => integer().references(Recordings, #id, onDelete: KeyAction.cascade)();
  IntColumn get startedAtMs => integer()();
  IntColumn get endedAtMs => integer()();
  TextColumn get piste => text().nullable()();
  TextColumn get pisteClass => text().nullable()();
  RealColumn get distanceM => real()();
  RealColumn get verticalM => real()();
  RealColumn get topSpeedKmh => real()();
}

@DriftDatabase(tables: [Recordings, TrackPoints, Runs])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _open() => driftDatabase(
        name: 'skitracker',
        web: DriftWebOptions(
          sqlite3Wasm: Uri.parse('sqlite3.wasm'),
          driftWorker: Uri.parse('drift_worker.js'),
        ),
      );

  Future<int> startRecording({required String clientId, required String areaId, required String source, required DateTime at}) =>
      into(recordings).insert(RecordingsCompanion.insert(
        clientId: clientId,
        areaId: areaId,
        startedAtMs: at.millisecondsSinceEpoch,
        source: source,
      ));

  Future<void> endRecording(int id, DateTime at) =>
      (update(recordings)..where((r) => r.id.equals(id)))
          .write(RecordingsCompanion(endedAtMs: Value(at.millisecondsSinceEpoch)));

  Future<void> addPoints(int recordingId, List<(TrackPoint, String?)> points) => batch((b) {
        b.insertAll(trackPoints, [
          for (final (p, profile) in points)
            TrackPointsCompanion.insert(
              recordingId: recordingId,
              timeMs: p.time.millisecondsSinceEpoch,
              lat: p.lat,
              lon: p.lon,
              gpsAlt: Value(p.gpsAlt),
              baroAlt: Value(p.baroAlt),
              speed: Value(p.speed),
              accuracy: Value(p.accuracy),
              profile: Value(profile),
            ),
        ]);
      });

  Future<List<TrackPoint>> pointsOf(int recordingId) async {
    final rows = await (select(trackPoints)
          ..where((t) => t.recordingId.equals(recordingId))
          ..orderBy([(t) => OrderingTerm(expression: t.timeMs)]))
        .get();
    return [
      for (final r in rows)
        TrackPoint(
          time: DateTime.fromMillisecondsSinceEpoch(r.timeMs, isUtc: true),
          lat: r.lat,
          lon: r.lon,
          gpsAlt: r.gpsAlt,
          baroAlt: r.baroAlt,
          speed: r.speed,
          accuracy: r.accuracy,
        ),
    ];
  }

  /// The recording that was not stopped (app killed during the day), if any.
  Future<Recording?> openRecording() => (select(recordings)
        ..where((r) => r.endedAtMs.isNull())
        ..orderBy([(r) => OrderingTerm.desc(r.startedAtMs)])
        ..limit(1))
      .getSingleOrNull();

  /// The most recent recording, finished or not.
  Future<Recording?> latestRecording() => (select(recordings)
        ..orderBy([(r) => OrderingTerm.desc(r.startedAtMs)])
        ..limit(1))
      .getSingleOrNull();

  /// Replaces the stored run summaries of a recording. Keeps client ids of runs
  /// that already existed (same start time) so uploads stay deduplicated.
  Future<void> saveRuns(int recordingId, List<RunsCompanion> fresh) => transaction(() async {
        final old = await (select(runs)..where((r) => r.recordingId.equals(recordingId))).get();
        final byStart = {for (final r in old) r.startedAtMs: r.clientId};
        await (delete(runs)..where((r) => r.recordingId.equals(recordingId))).go();
        for (final r in fresh) {
          final keep = byStart[r.startedAtMs.value];
          await into(runs).insert(keep == null ? r : r.copyWith(clientId: Value(keep)));
        }
      });

  Future<List<Run>> runsOf(int recordingId) => (select(runs)
        ..where((r) => r.recordingId.equals(recordingId))
        ..orderBy([(r) => OrderingTerm(expression: r.startedAtMs)]))
      .get();
}
