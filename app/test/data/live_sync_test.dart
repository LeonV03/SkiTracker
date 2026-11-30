import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/data/local/settings_store.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/data/remote/live_models.dart';
import 'package:skitracker/data/remote/live_sharer.dart';
import 'package:skitracker/data/remote/outbox_sync.dart';
import 'package:skitracker/features/group/friends_controller.dart';
import 'package:skitracker/features/group/group_controller.dart';
import 'package:skitracker/features/group/leaderboard_controller.dart';
import 'package:skitracker/features/group/schnaps_counter.dart';
import 'package:skitracker/tracking/analysis/track_point.dart';
import 'package:skitracker/tracking/location/gps_profile.dart';
import 'package:skitracker/tracking/location/location_source.dart';
import 'package:skitracker/tracking/recorder.dart';

import '../analysis/day_analysis_test.dart' show loadGeo;
import '../features/group_fakes.dart';

const tim = Profile(name: 'Tim', color: '#3B82F6');

/// GPS you can push fixes into.
class PushSource implements LocationSource {
  final controller = StreamController<TrackPoint>();

  @override
  Stream<TrackPoint> start(GpsRequest request) => controller.stream;

  @override
  Future<void> update(GpsRequest request) async {}

  @override
  Future<void> stop() async {}

  @override
  bool get isReplay => false;
}

RunsCompanion run(String clientId, int recordingId, int startMin, {double distance = 1200, String? cls = 'red'}) =>
    RunsCompanion.insert(
      clientId: clientId,
      recordingId: recordingId,
      startedAtMs: DateTime.utc(2027, 1, 30, 10, startMin).millisecondsSinceEpoch,
      endedAtMs: DateTime.utc(2027, 1, 30, 10, startMin + 4).millisecondsSinceEpoch,
      piste: const Value('7 Achter-Kogel'),
      pisteClass: Value(cls),
      distanceM: distance,
      verticalM: 320,
      topSpeedKmh: 71.4,
    );

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  group('OutboxSync', () {
    late FakeGroupBackend server;
    late DateTime now;
    late OutboxSync outbox;
    var inGroup = true;

    setUp(() {
      server = FakeGroupBackend();
      now = DateTime.utc(2027, 1, 30, 12);
      inGroup = true;
      outbox = OutboxSync(db: db, backend: server, canSend: () => inGroup, now: () => now);
    });
    tearDown(() => outbox.dispose());

    Future<int> recording() =>
        db.startRecording(clientId: 'rec', areaId: 'ssz', source: 'gps', at: DateTime.utc(2027, 1, 30, 9));

    test('sends new runs once; unchanged runs are not sent again', () async {
      final rec = await recording();
      await db.saveRuns(rec, [run('a', rec, 0), run('b', rec, 10)]);
      await outbox.queueRuns(rec);
      expect(outbox.pending, 2);

      expect(await outbox.flush(), isTrue);
      expect(server.runs.keys, unorderedEquals(['a', 'b']));
      expect(server.runs['a']!['difficulty'], 'intermediate');
      expect(server.runs['a']!['started_at'], '2027-01-30T10:00:00.000Z');
      expect(outbox.pending, 0);

      final callsBefore = server.calls;
      await outbox.queueRuns(rec);
      expect(outbox.pending, 0, reason: 'nothing changed');
      await outbox.flush();
      expect(server.calls, callsBefore);
    });

    test('a run that grows is sent again; a run that disappears is deleted', () async {
      final rec = await recording();
      await db.saveRuns(rec, [run('a', rec, 0), run('b', rec, 10)]);
      await outbox.queueRuns(rec);
      await outbox.flush();

      // The analysis merged b away and a got longer.
      await db.saveRuns(rec, [run('a', rec, 0, distance: 2500)]);
      await outbox.queueRuns(rec);
      await outbox.flush();
      expect(server.runs.keys, ['a']);
      expect(server.runs['a']!['distance_m'], 2500);
    });

    test('a pending run that disappears before sending is never sent', () async {
      final rec = await recording();
      await db.saveRuns(rec, [run('a', rec, 0), run('ghost', rec, 10)]);
      await outbox.queueRuns(rec);
      await db.saveRuns(rec, [run('a', rec, 0)]);
      await outbox.queueRuns(rec);
      await outbox.flush();
      expect(server.runs.keys, ['a']);
    });

    test('offline: keeps everything and waits 1, 2, 5, 10, 10 minutes', () async {
      final rec = await recording();
      await db.saveRuns(rec, [run('a', rec, 0)]);
      await outbox.queueRuns(rec);
      server.offline = true;

      final waits = <int>[];
      for (var i = 0; i < 5; i++) {
        expect(await outbox.flush(), isFalse);
        waits.add(outbox.retryAt!.difference(now).inMinutes);
        expect(await outbox.flush(), isFalse, reason: 'no retry before the wait is over');
        now = outbox.retryAt!;
      }
      expect(waits, [1, 2, 5, 10, 10]);
      expect(outbox.pending, 1);

      server.offline = false;
      expect(await outbox.flush(), isTrue);
      expect(server.runs.keys, ['a']);
      expect(outbox.retryAt, isNull);
    });

    test('sending twice is safe (same client id)', () async {
      final rec = await recording();
      await db.saveRuns(rec, [run('a', rec, 0)]);
      await outbox.queueRuns(rec);
      await outbox.flush();
      // As if the answer got lost: the same run is queued again.
      await db.enqueue(OutboxSync.kindRunUpsert, 'a', '{"recording":$rec,"row":"{\\"client_id\\":\\"a\\"}"}');
      await outbox.flush(force: true);
      expect(server.runs.length, 1);
    });

    test('not in a group: nothing is sent, the queue waits', () async {
      inGroup = false;
      final rec = await recording();
      await db.saveRuns(rec, [run('a', rec, 0)]);
      await outbox.queueRuns(rec);
      expect(await outbox.flush(), isFalse);
      expect(server.calls, 0);
      inGroup = true;
      expect(await outbox.flush(), isTrue);
      expect(server.runs.keys, ['a']);
    });

    test('a message the server keeps refusing is dropped in the end', () async {
      final rec = await recording();
      await db.saveRuns(rec, [run('a', rec, 0)]);
      await outbox.queueRuns(rec);
      server.refuse = 'check violation';
      for (var i = 0; i < OutboxSync.maxAttempts; i++) {
        await outbox.flush(force: true);
      }
      expect(outbox.pending, 0);
    });

    test('schnaps and the sharing switch go through the queue', () async {
      final counter = SchnapsCounter(db: db, outbox: outbox, now: () => now);
      expect(await counter.add(), 1);
      expect(await counter.add(), 2);
      await outbox.flush(force: true);
      expect(server.schnaps.length, 2);

      await outbox.queueSharing('g1', false);
      await outbox.queueSharing('g1', true); // replaces the waiting one
      expect(outbox.pending, 1);
      await outbox.flush(force: true);
      expect(server.sharingByGroup['g1'], isTrue);
    });

    test('piste colors map to the difficulties the table accepts', () {
      expect(OutboxSync.difficultyFor('blue'), 'easy');
      expect(OutboxSync.difficultyFor('black'), 'advanced');
      expect(OutboxSync.difficultyFor('skiroute'), 'freeride');
      expect(OutboxSync.difficultyFor(null), isNull);
    });
  });

  group('LiveSharer', () {
    final geo = loadGeo();
    late FakeGroupBackend server;
    late GroupController groupC;
    late Recorder recorder;
    late PushSource gps;
    late DateTime now;
    late LiveSharer sharer;

    TrackPoint fix(double lat, double lon) =>
        TrackPoint(time: now, lat: lat, lon: lon, gpsAlt: 1500, speed: 10, accuracy: 5);

    setUp(() async {
      server = FakeGroupBackend();
      groupC = await groupController(backend: server);
      await groupC.create(name: 'X', areaId: 'ssz');
      recorder = Recorder(db: db, analysisEvery: const Duration(hours: 1));
      gps = PushSource();
      now = DateTime.utc(2027, 1, 30, 11);
      sharer = LiveSharer(recorder: recorder, group: groupC, backend: server, now: () => now);
    });

    tearDown(() async {
      sharer.stop();
      await recorder.stop();
    });

    Future<void> startWith(TrackPoint p) async {
      await recorder.start(areaId: 'ssz', geo: geo, source: gps);
      gps.controller.add(p);
      await Future<void>.delayed(Duration.zero);
    }

    test('interval per battery mode', () {
      expect(LiveSharer.intervalFor(BatteryMode.zuinig).inSeconds, 60);
      expect(LiveSharer.intervalFor(BatteryMode.normaal).inSeconds, 30);
      expect(LiveSharer.intervalFor(BatteryMode.precies).inSeconds, 15);
    });

    test('status from the GPS profile', () {
      expect(LiveSharer.statusFor(GpsProfile.run, nearHut: true), LiveStatus.piste);
      expect(LiveSharer.statusFor(GpsProfile.lift, nearHut: false), LiveStatus.lift);
      expect(LiveSharer.statusFor(GpsProfile.still, nearHut: true), LiveStatus.hut);
      expect(LiveSharer.statusFor(GpsProfile.still, nearHut: false), LiveStatus.pauze);
    });

    test('sends at most once per 30 s while recording', () async {
      await startWith(fix(47.34, 13.39));
      expect(await sharer.tick(), isTrue);
      expect(server.positions['me']!.groupId, groupC.group!.id);
      expect(server.positions['me']!.status, LiveStatus.piste);

      now = now.add(const Duration(seconds: 20));
      expect(await sharer.tick(), isFalse);
      now = now.add(const Duration(seconds: 10));
      expect(await sharer.tick(), isTrue);
    });

    test('nothing is sent when sharing is paused or when not recording', () async {
      await startWith(fix(47.34, 13.39));
      await groupC.setSharing(false);
      expect(await sharer.tick(), isFalse);
      await groupC.setSharing(true);
      await recorder.pause();
      expect(await sharer.tick(), isFalse);
      expect(server.positions, isEmpty);
    });

    test('offline: backs off instead of trying every tick', () async {
      await startWith(fix(47.34, 13.39));
      server.offline = true;
      expect(await sharer.tick(), isFalse);
      expect(sharer.retryAt!.difference(now).inMinutes, 1);
      server.offline = false;
      now = now.add(const Duration(seconds: 30));
      expect(await sharer.tick(), isFalse, reason: 'still waiting');
      now = sharer.retryAt!;
      expect(await sharer.tick(), isTrue);
    });
  });

  group('FriendsController', () {
    late FakeGroupBackend server;
    late GroupController groupC;
    late FriendsController friends;

    setUp(() async {
      server = FakeGroupBackend();
      final g = server.addGroup('ABC234', 'Wagrain', members: {'tim': tim});
      groupC = await groupController(backend: server);
      await groupC.join(g.code);
      friends = FriendsController(db: db, group: groupC, backend: server);
    });
    tearDown(() => friends.dispose());

    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 10));

    LivePosition timAt(DateTime at, {LiveStatus status = LiveStatus.lift}) => LivePosition(
        userId: 'tim', groupId: groupC.group!.id, lat: 47.3, lon: 13.4, status: status, recordedAt: at);

    test('Realtime only while the map is open and the app is in front', () async {
      server.positions['tim'] = timAt(DateTime.utc(2027, 1, 30, 10));
      friends.setMapVisible(true);
      await settle();
      expect(friends.live, isTrue);
      expect(friends.friends.single.name, 'Tim');
      expect(friends.friends.single.status, LiveStatus.lift);

      server.listeners.single(timAt(DateTime.utc(2027, 1, 30, 10, 1), status: LiveStatus.piste));
      await settle();
      expect(friends.friends.single.status, LiveStatus.piste);

      friends.setForeground(false);
      await settle();
      expect(friends.live, isFalse);
      expect(server.listeners, isEmpty);

      friends.setForeground(true);
      friends.setMapVisible(false);
      await settle();
      expect(friends.live, isFalse);
    });

    test('positions are kept on the phone for offline use', () async {
      server.positions['tim'] = timAt(DateTime.utc(2027, 1, 30, 10));
      friends.setMapVisible(true);
      await settle();
      friends.dispose();

      server.offline = true;
      friends = FriendsController(db: db, group: groupC, backend: server);
      friends.setMapVisible(true);
      await settle();
      expect(friends.live, isFalse);
      expect(friends.friends.single.hasPosition, isTrue);
      expect(friends.friends.single.name, 'Tim');
    });

    test('older Realtime messages do not overwrite newer ones; delete clears', () async {
      friends.setMapVisible(true);
      await settle();
      server.listeners.single(timAt(DateTime.utc(2027, 1, 30, 10, 5)));
      server.listeners.single(timAt(DateTime.utc(2027, 1, 30, 10, 1), status: LiveStatus.hut));
      await settle();
      expect(friends.friends.single.status, LiveStatus.lift);

      server.removeListeners.single('tim');
      await settle();
      expect(friends.friends.single.hasPosition, isFalse);
    });

    test('status line in Dutch', () {
      final now = DateTime.utc(2027, 1, 30, 10, 30);
      Friend at(Duration ago) => Friend(
          userId: 't', name: 'Tim', color: '#000000', lat: 1, lon: 1, status: LiveStatus.hut, recordedAt: now.subtract(ago));
      expect(friendStatusLine(at(const Duration(seconds: 40)), now), 'In een hut · nu');
      expect(friendStatusLine(at(const Duration(minutes: 14)), now), 'In een hut · 14 min geleden');
      expect(friendStatusLine(at(const Duration(hours: 3)), now), 'In een hut · 3 uur geleden');
      expect(friendStatusLine(const Friend(userId: 't', name: 'Tim', color: '#000000'), now), 'Nog geen positie');
    });
  });

  group('LeaderboardController', () {
    const rows = [
      LeaderboardRow(userId: 'me', name: 'Leon', color: '#7DD3FC', topSpeedKmh: 81, distanceKm: 38.4, verticalM: 6120, runs: 20, schnaps: 2),
      LeaderboardRow(userId: 'tim', name: 'Tim', color: '#3B82F6', topSpeedKmh: 87, distanceKm: 41.2, verticalM: 6480, runs: 22, schnaps: 1),
    ];

    test('sorts per metric and keeps the last result for offline', () async {
      final server = FakeGroupBackend()..board = rows;
      final settings = MemorySettingsStore(profile: leon);
      final groupC = await groupController(backend: server, settings: settings);
      await groupC.create(name: 'X', areaId: 'ssz');
      final now = DateTime(2027, 1, 30, 15);
      final board = LeaderboardController(group: groupC, settings: settings, backend: server, now: () => now);

      await board.refresh();
      expect(board.rows.first.name, 'Tim');
      board.setMetric(LeaderboardMetric.schnaps);
      expect(board.rows.first.name, 'Leon');
      expect(server.lastBoardRange, (DateTime(2027, 1, 30), DateTime(2027, 1, 31)));

      server.offline = true;
      await board.refresh();
      expect(board.fromCache, isTrue);
      expect(board.rows.length, 2);
    });

    test('the trip runs over the group dates, else over everything', () {
      final now = DateTime(2027, 2, 2, 15);
      final dated = Group(id: 'g', code: 'K7Q4ZM', name: 'X', areaId: 'ssz', startsOn: DateTime(2027, 1, 30), endsOn: DateTime(2027, 2, 6));
      expect(periodRange(LeaderboardPeriod.trip, dated, now), (DateTime(2027, 1, 30), DateTime(2027, 2, 7)));
      const open = Group(id: 'g', code: 'K7Q4ZM', name: 'X', areaId: 'ssz');
      final (from, to) = periodRange(LeaderboardPeriod.trip, open, now);
      expect(from.year, 2000);
      expect(to, DateTime(2027, 2, 3));
    });
  });
}
