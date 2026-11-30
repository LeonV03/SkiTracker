import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../data/local/database.dart';
import '../../data/remote/outbox_sync.dart';
import '../../tracking/recorder.dart';

/// +1 Schnaps: stored on the phone, sent to the group via the outbox.
class SchnapsCounter {
  SchnapsCounter({required this.db, required this.outbox, this.recorder, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final AppDatabase db;
  final OutboxSync outbox;
  final Recorder? recorder;
  final DateTime Function() _now;

  /// Adds one and returns today's count. The hut you are at is noted when known.
  Future<int> add() async {
    final now = _now().toUtc();
    final p = recorder?.lastPoint;
    final hut = p == null ? null : recorder?.geo?.nearestHut(p.lon, p.lat);
    final row = SchnapsLogCompanion.insert(
      clientId: const Uuid().v4(),
      atMs: now.millisecondsSinceEpoch,
      hutName: Value(hut?.name),
    );
    await db.addSchnaps(row);
    await outbox.queueSchnaps(SchnapsRow(
      id: 0,
      clientId: row.clientId.value,
      atMs: row.atMs.value,
      hutOsmId: null,
      hutName: hut?.name,
    ));
    unawaited(outbox.flush(force: true));
    final local = _now();
    return db.schnapsSince(DateTime(local.year, local.month, local.day));
  }
}
