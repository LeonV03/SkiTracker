import 'dart:async';
import 'dart:convert';
import 'dart:math' show max, min;

import 'package:flutter/foundation.dart';

import '../local/database.dart';
import 'group_models.dart';
import 'live_models.dart';

/// Empties the outbox when there is a connection (docs/ARCHITECTUUR.md).
///
/// Everything is stored on the phone first. Sending twice is safe: the server
/// keys runs and schnaps on (user_id, client_id). Without signal it does not
/// keep trying: the wait grows 1, 2, 5, 10 minutes (docs/BATTERIJ.md).
class OutboxSync extends ChangeNotifier {
  OutboxSync({
    required this.db,
    required this.backend,
    required this.canSend,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final AppDatabase db;
  final LiveBackend? backend;

  /// False while not in a group or without a profile on the server.
  final bool Function() canSend;
  final DateTime Function() _now;

  static const backoff = [Duration(minutes: 1), Duration(minutes: 2), Duration(minutes: 5), Duration(minutes: 10)];

  /// A message the server keeps refusing is dropped after this many tries.
  static const maxAttempts = 8;

  static const kindRunUpsert = 'run_upsert';
  static const kindRunDelete = 'run_delete';
  static const kindSchnaps = 'schnaps';
  static const kindSharing = 'sharing';

  DateTime? retryAt;
  int _failures = 0;
  bool _flushing = false;
  Timer? _retry;

  /// Messages waiting; shown as "n wachten op bereik".
  int pending = 0;

  // ── Queueing ──────────────────────────────────────────────

  /// Compares the runs of a recording with what the server has and queues
  /// only the differences: changed or new runs, and runs that disappeared.
  Future<void> queueRuns(int recordingId) async {
    final runs = await db.runsOf(recordingId);
    final synced = {for (final s in await db.syncedRunsOf(recordingId)) s.clientId: s.payload};
    final current = <String>{};

    for (final r in runs) {
      current.add(r.clientId);
      final row = jsonEncode(runRow(r));
      if (synced[r.clientId] == row) continue;
      await db.enqueue(kindRunUpsert, r.clientId, jsonEncode({'recording': recordingId, 'row': row}), now: _now());
    }

    for (final item in await db.pendingOutbox()) {
      if (item.kind != kindRunUpsert || current.contains(item.key)) continue;
      if ((jsonDecode(item.payload) as Map)['recording'] == recordingId) await db.removeSent(item);
    }
    for (final gone in synced.keys.where((id) => !current.contains(id))) {
      await db.enqueue(kindRunDelete, gone, jsonEncode({'recording': recordingId}), now: _now());
    }
    await _refreshCount();
  }

  Future<void> queueSchnaps(SchnapsRow s) async {
    await db.enqueue(
      kindSchnaps,
      s.clientId,
      jsonEncode({
        'client_id': s.clientId,
        'at': DateTime.fromMillisecondsSinceEpoch(s.atMs, isUtc: true).toIso8601String(),
        'hut_osm_id': s.hutOsmId,
        'hut_name': s.hutName,
      }),
      now: _now(),
    );
    await _refreshCount();
  }

  Future<void> queueSharing(String groupId, bool sharing) async {
    await db.enqueue(kindSharing, groupId, jsonEncode({'sharing': sharing}), now: _now());
    await _refreshCount();
  }

  /// The row as the `runs` table wants it.
  static Map<String, dynamic> runRow(Run r) => {
        'client_id': r.clientId,
        'started_at': DateTime.fromMillisecondsSinceEpoch(r.startedAtMs, isUtc: true).toIso8601String(),
        'ended_at': DateTime.fromMillisecondsSinceEpoch(max(r.endedAtMs, r.startedAtMs), isUtc: true).toIso8601String(),
        'piste_name': r.piste,
        'difficulty': difficultyFor(r.pisteClass),
        'distance_m': _round(max(0, r.distanceM)),
        'vertical_m': _round(max(0, r.verticalM)),
        'top_speed_kmh': _round(r.topSpeedKmh.clamp(0, 200).toDouble()),
      };

  static double _round(num v) => (v * 10).roundToDouble() / 10;

  /// Austrian piste colors to the OSM difficulty values the table accepts.
  static String? difficultyFor(String? pisteClass) => switch (pisteClass) {
        'blue' => 'easy',
        'red' => 'intermediate',
        'black' => 'advanced',
        'skiroute' => 'freeride',
        _ => null,
      };

  // ── Sending ───────────────────────────────────────────────

  /// Sends everything waiting. [force] ignores the back-off (pull to refresh).
  Future<bool> flush({bool force = false}) async {
    final b = backend;
    if (_flushing || b == null || !canSend()) return false;
    if (!force && retryAt != null && _now().isBefore(retryAt!)) return false;
    _flushing = true;
    try {
      final items = await db.pendingOutbox();
      if (items.isEmpty) {
        _succeeded();
        return true;
      }
      List<OutboxItem> of(String kind) => items.where((i) => i.kind == kind).toList();

      await _send(of(kindRunUpsert), (batch) async {
        final rows = [for (final i in batch) jsonDecode(_inner(i)['row'] as String) as Map<String, dynamic>];
        await b.upsertRuns(rows);
        for (final i in batch) {
          await db.markRunSynced(i.key, _inner(i)['recording'] as int, _inner(i)['row'] as String);
        }
      });
      await _send(of(kindRunDelete), (batch) async {
        await b.deleteRuns([for (final i in batch) i.key]);
        for (final i in batch) {
          await db.forgetSyncedRun(i.key);
        }
      });
      await _send(of(kindSchnaps), (batch) async {
        await b.insertSchnaps([for (final i in batch) _inner(i)]);
      });
      for (final i in of(kindSharing)) {
        await _send([i], (batch) => b.setSharing(i.key, _inner(i)['sharing'] as bool));
      }
      _succeeded();
      return true;
    } on GroupException catch (e) {
      debugPrint('outbox: ${e.message}');
      _failed();
      return false;
    } finally {
      _flushing = false;
      await _refreshCount();
    }
  }

  static Map<String, dynamic> _inner(OutboxItem i) => jsonDecode(i.payload) as Map<String, dynamic>;

  Future<void> _send(List<OutboxItem> batch, Future<void> Function(List<OutboxItem>) send) async {
    if (batch.isEmpty) return;
    try {
      await send(batch);
      for (final i in batch) {
        await db.removeSent(i);
      }
    } on GroupException catch (e) {
      if (e.message != GroupException.offline.message) {
        // Refused by the server: count, and give up on it eventually.
        for (final i in batch) {
          if (i.attempts + 1 >= maxAttempts) {
            debugPrint('outbox: dropping ${i.kind} ${i.key}: ${e.message}');
            await db.removeSent(i);
          } else {
            await db.markAttempt(i);
          }
        }
      }
      rethrow;
    }
  }

  void _succeeded() {
    _failures = 0;
    retryAt = null;
    _retry?.cancel();
  }

  void _failed() {
    _failures++;
    final wait = backoff[min(_failures, backoff.length) - 1];
    retryAt = _now().add(wait);
    _retry?.cancel();
    _retry = Timer(wait, () => unawaited(flush()));
  }

  Future<void> _refreshCount() async {
    final n = (await db.pendingOutbox()).length;
    if (n != pending) {
      pending = n;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _retry?.cancel();
    super.dispose();
  }
}
