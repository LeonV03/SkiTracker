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

  /// Full piste descents in this run, as a JSON list (PisteEffort.toJson).
  TextColumn get efforts => text().withDefault(const Constant('[]'))();
}

/// Messages waiting for a connection (docs/ARCHITECTUUR.md, offline-first).
/// One row per [key]: a newer version of the same thing replaces the old one.
@DataClassName('OutboxItem')
class Outbox extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// run_upsert, run_delete, sharing.
  TextColumn get kind => text()();

  /// What the message is about, e.g. the run's client id. Unique per kind.
  TextColumn get key => text()();
  TextColumn get payload => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  IntColumn get createdAtMs => integer()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {kind, key},
      ];
}

/// What the server has of our runs, so only changed runs are sent again.
@DataClassName('SyncedRun')
class SyncedRuns extends Table {
  TextColumn get clientId => text()();
  IntColumn get recordingId => integer()();

  /// The exact payload that was accepted by the server.
  TextColumn get payload => text()();

  @override
  Set<Column> get primaryKey => {clientId};
}

/// Last known position of each friend, so the map shows them without signal.
@DataClassName('FriendRow')
class FriendsCache extends Table {
  TextColumn get userId => text()();
  TextColumn get groupId => text()();
  TextColumn get name => text()();
  TextColumn get color => text()();
  RealColumn get lat => real().nullable()();
  RealColumn get lon => real().nullable()();
  TextColumn get status => text().nullable()();
  RealColumn get speedKmh => real().nullable()();
  IntColumn get recordedAtMs => integer().nullable()();

  @override
  Set<Column> get primaryKey => {userId};
}

@DriftDatabase(tables: [Recordings, TrackPoints, Runs, Outbox, SyncedRuns, FriendsCache])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(outbox);
            await m.createTable(syncedRuns);
            await m.createTable(friendsCache);
          }
          if (from < 3) {
            // The schnaps counter was removed (v2 had a schnaps_log table).
            await customStatement('DROP TABLE IF EXISTS schnaps_log');
            await customStatement("DELETE FROM outbox WHERE kind = 'schnaps'");
          }
          if (from < 4) {
            // Piste competitions: efforts per run.
            await m.addColumn(runs, runs.efforts);
          }
        },
      );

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

  /// Every recording with its run totals, newest first (the history).
  Future<List<RecordingSummary>> recordingSummaries() async {
    final recs = await (select(recordings)..orderBy([(r) => OrderingTerm.desc(r.startedAtMs)])).get();
    final all = await select(runs).get();
    final byRec = <int, List<Run>>{};
    for (final r in all) {
      (byRec[r.recordingId] ??= []).add(r);
    }
    return [for (final rec in recs) RecordingSummary.of(rec, byRec[rec.id] ?? const [])];
  }

  Future<Recording?> recordingById(int id) =>
      (select(recordings)..where((r) => r.id.equals(id))).getSingleOrNull();

  /// Removes a recording with its points and runs (explicitly: SQLite does
  /// not cascade without the foreign_keys pragma).
  Future<void> deleteRecording(int id) => transaction(() async {
        await (delete(trackPoints)..where((p) => p.recordingId.equals(id))).go();
        await (delete(runs)..where((r) => r.recordingId.equals(id))).go();
        await (delete(recordings)..where((r) => r.id.equals(id))).go();
      });

  Future<List<Run>> runsOf(int recordingId) => (select(runs)
        ..where((r) => r.recordingId.equals(recordingId))
        ..orderBy([(r) => OrderingTerm(expression: r.startedAtMs)]))
      .get();

  // ── Outbox ──────────────────────────────────────────────────

  /// Queues a message; replaces a waiting one with the same kind and key.
  Future<void> enqueue(String kind, String key, String payload, {DateTime? now}) =>
      into(outbox).insert(
        OutboxCompanion.insert(
          kind: kind,
          key: key,
          payload: payload,
          createdAtMs: (now ?? DateTime.now()).millisecondsSinceEpoch,
        ),
        onConflict: DoUpdate(
          (_) => OutboxCompanion(payload: Value(payload), attempts: const Value(0)),
          target: [outbox.kind, outbox.key],
        ),
      );

  Future<List<OutboxItem>> pendingOutbox() =>
      (select(outbox)..orderBy([(o) => OrderingTerm(expression: o.id)])).get();

  Stream<int> watchOutboxCount() => outbox.count().watchSingle();

  /// Removes a sent message, unless it was replaced by a newer version meanwhile.
  Future<void> removeSent(OutboxItem item) =>
      (delete(outbox)..where((o) => o.id.equals(item.id) & o.payload.equals(item.payload))).go();

  Future<void> markAttempt(OutboxItem item) => (update(outbox)..where((o) => o.id.equals(item.id)))
      .write(OutboxCompanion(attempts: Value(item.attempts + 1)));

  Future<List<SyncedRun>> syncedRunsOf(int recordingId) =>
      (select(syncedRuns)..where((s) => s.recordingId.equals(recordingId))).get();

  Future<void> markRunSynced(String clientId, int recordingId, String payload) =>
      into(syncedRuns).insertOnConflictUpdate(
          SyncedRunsCompanion.insert(clientId: clientId, recordingId: recordingId, payload: payload));

  Future<void> forgetSyncedRun(String clientId) =>
      (delete(syncedRuns)..where((s) => s.clientId.equals(clientId))).go();

  // ── Friends ─────────────────────────────────────────────────

  Future<List<FriendRow>> friendsOf(String groupId) =>
      (select(friendsCache)..where((f) => f.groupId.equals(groupId))).get();

  Stream<List<FriendRow>> watchFriends(String groupId) =>
      (select(friendsCache)..where((f) => f.groupId.equals(groupId))).watch();

  Future<void> saveFriend(FriendsCacheCompanion row) => into(friendsCache).insertOnConflictUpdate(row);

  /// Keeps only these members of the group; positions of others are dropped.
  Future<void> keepFriends(String groupId, Set<String> userIds) => (delete(friendsCache)
        ..where((f) => f.groupId.equals(groupId).not() | f.userId.isNotIn(userIds)))
      .go();
}


/// One recorded day in the history list.
class RecordingSummary {
  const RecordingSummary({
    required this.recording,
    required this.runs,
    required this.distanceM,
    required this.verticalM,
    required this.topSpeedKmh,
  });

  factory RecordingSummary.of(Recording rec, List<Run> runs) => RecordingSummary(
        recording: rec,
        runs: runs.length,
        distanceM: runs.fold(0.0, (t, r) => t + r.distanceM),
        verticalM: runs.fold(0.0, (t, r) => t + r.verticalM),
        topSpeedKmh: runs.fold(0.0, (t, r) => r.topSpeedKmh > t ? r.topSpeedKmh : t),
      );

  final Recording recording;
  final int runs;
  final double distanceM;
  final double verticalM;
  final double topSpeedKmh;

  DateTime get start => DateTime.fromMillisecondsSinceEpoch(recording.startedAtMs);
}
