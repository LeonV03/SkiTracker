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
/// keys runs on (user_id, client_id). Without signal it does not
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
  static const kindSharing = 'sharing';
  static const kindMeetupUpsert = 'meetup_upsert';
  static const kindMeetupDelete = 'meetup_delete';
  static const kindMeetupSeen = 'meetup_seen';

  DateTime? retryAt;
  int _failures = 0;
  bool _flushing = false;
  Timer? _retry;

  /// Messages waiting; shown as "n wachten op bereik".
  int pending = 0;

  /// Called after a successful flush (the meetups then fetch again).
  void Function()? onSent;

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

  Future<void> queueSharing(String groupId, bool sharing) async {
    await db.enqueue(kindSharing, groupId, jsonEncode({'sharing': sharing}), now: _now());
    await _refreshCount();
  }

  Future<void> queueMeetup(Meetup m) async {
    await db.enqueue(kindMeetupUpsert, m.id, jsonEncode(m.toJson()), now: _now());
    await _refreshCount();
  }

  /// A meetup that never reached the server is simply not sent.
  Future<void> queueMeetupDelete(String id) async {
    for (final item in await db.pendingOutbox()) {
      if (item.kind == kindMeetupUpsert && item.key == id) await db.removeSent(item);
    }
    await db.enqueue(kindMeetupDelete, id, '{}', now: _now());
    await _refreshCount();
  }

  Future<void> queueMeetupSeen(String meetupId) async {
    final waiting = await db.pendingOutbox();
    if (waiting.any((i) => i.kind == kindMeetupSeen && i.key == meetupId)) return;
    await db.enqueue(kindMeetupSeen, meetupId, '{}', now: _now());
    await _refreshCount();
  }

  /// Ids of meetups still waiting to be sent, removed or confirmed as seen.
  Future<({Set<String> upserts, Set<String> deletes, Set<String> seen})> pendingMeetups() async {
    final items = await db.pendingOutbox();
    return (
      upserts: {for (final i in items) if (i.kind == kindMeetupUpsert) i.key},
      deletes: {for (final i in items) if (i.kind == kindMeetupDelete) i.key},
      seen: {for (final i in items) if (i.kind == kindMeetupSeen) i.key},
    );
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
        'efforts': jsonDecode(r.efforts),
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
      for (final i in of(kindSharing)) {
        await _send([i], (batch) => b.setSharing(i.key, _inner(i)['sharing'] as bool));
      }
      for (final i in of(kindMeetupUpsert)) {
        final m = Meetup.fromJson(_inner(i));
        if (m == null) {
          await db.removeSent(i);
          continue;
        }
        await _send([i], (_) => b.upsertMeetup(m));
      }
      for (final i in of(kindMeetupDelete)) {
        await _send([i], (_) => b.deleteMeetup(i.key));
      }
      // After the upserts: my own new meetup must exist before "seen".
      for (final i in of(kindMeetupSeen)) {
        await _send([i], (_) => b.markMeetupSeen(i.key));
      }
      _succeeded();
      onSent?.call();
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
