// Runs against a real Supabase (local `supabase start`). Skipped unless set:
//   $env:SUPABASE_TEST_URL = "http://127.0.0.1:54321"
//   $env:SUPABASE_TEST_KEY = "<publishable key from supabase status>"
//   flutter test test/integration
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/data/remote/live_models.dart';
import 'package:skitracker/data/remote/supabase_backend.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _url = Platform.environment['SUPABASE_TEST_URL'];
final _key = Platform.environment['SUPABASE_TEST_KEY'];

/// One phone: its own client and its own anonymous user.
SupabaseGroupBackend phone() => SupabaseGroupBackend(SupabaseClient(
      _url!,
      _key!,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    ));

void main() {
  final skip = _url == null || _key == null ? 'SUPABASE_TEST_URL / SUPABASE_TEST_KEY not set' : null;

  test('two anonymous phones: create, join, members, RLS, leave', () async {
    final a = phone(), b = phone(), outsider = phone();
    final idA = await a.ensureSignedIn();
    final idB = await b.ensureSignedIn();
    await outsider.ensureSignedIn();
    expect(idA, isNot(idB));
    expect(await a.ensureSignedIn(), idA, reason: 'second call keeps the session');

    // A profile is required before creating or joining.
    await expectLater(b.joinGroup('ABC234'), throwsA(isA<GroupException>()));

    await a.saveProfile(const Profile(name: 'Leon', color: '#F97316'));
    await b.saveProfile(const Profile(name: 'Tim', color: '#D946EF'));
    await a.saveProfile(const Profile(name: 'Leon', color: '#84CC16')); // upsert

    final g = await a.createGroup(name: 'Flachau 2027', areaId: 'snow-space-salzburg', startsOn: DateTime(2027, 1, 30));
    expect(GroupCode.isValid(g.code), isTrue, reason: g.code);
    expect(g.startsOn, DateTime(2027, 1, 30));

    // Sloppy code as typed from WhatsApp.
    final joined = await b.joinGroup(' ${GroupCode.format(g.code).toLowerCase()} ');
    expect(joined.id, g.id);
    await b.joinGroup(g.code); // joining twice is fine

    final members = await b.members(g.id);
    expect({for (final m in members) m.name: m.color}, {'Leon': '#84CC16', 'Tim': '#D946EF'});

    // RLS: someone outside the group sees nothing.
    expect(await outsider.fetchGroup(g.id), isNull);
    expect(await outsider.members(g.id), isEmpty);

    await expectLater(
      b.joinGroup('ZZZZZZ'),
      throwsA(isA<GroupException>().having((e) => e.message, 'message', 'Geen groep gevonden met deze code.')),
    );

    await b.leaveGroup(g.id);
    expect(await b.fetchGroup(g.id), isNull);
    expect((await a.members(g.id)).map((m) => m.name), ['Leon']);
  }, skip: skip);

  test('account gone on the server (database reset): saving the profile starts a fresh one', () async {
    final a = phone();
    final oldId = await a.ensureSignedIn();
    // Delete the user as `supabase db reset` would; needs the local Docker database.
    final deleted = await Process.run('docker', [
      'exec', 'supabase_db_skitracker', 'psql', '-U', 'postgres', '-c', "delete from auth.users where id = '$oldId'",
    ]);
    if (deleted.exitCode != 0) {
      markTestSkipped('local database container not available');
      return;
    }

    await a.saveProfile(const Profile(name: 'Leon', color: '#F97316'));
    final newId = await a.ensureSignedIn();
    expect(newId, isNot(oldId));
    final g = await a.createGroup(name: 'Na reset', areaId: 'snow-space-salzburg');
    expect((await a.members(g.id)).map((m) => m.name), ['Leon']);
  }, skip: skip);

  test('live sharing, runs and the leaderboard', () async {
    final a = phone(), b = phone(), outsider = phone();
    final idA = await a.ensureSignedIn();
    final idB = await b.ensureSignedIn();
    await outsider.ensureSignedIn();
    await a.saveProfile(const Profile(name: 'Leon', color: '#F97316'));
    await b.saveProfile(const Profile(name: 'Tim', color: '#D946EF'));
    await outsider.saveProfile(const Profile(name: 'Vreemde', color: '#FACC15'));
    final g = await a.createGroup(name: 'Live test', areaId: 'snow-space-salzburg');
    await b.joinGroup(g.code);

    // Realtime: A listens, B moves.
    final seen = <LivePosition>[];
    final removed = <String>[];
    final stop = await a.watchLivePositions(g.id, seen.add, onRemove: removed.add);
    // Let the channel join; under load (full test run) 2 s was sometimes too short.
    await Future<void>.delayed(const Duration(seconds: 5));

    final at = DateTime.now().toUtc();
    await b.upsertLivePosition(LivePosition(
        userId: idB, groupId: g.id, lat: 47.34, lon: 13.39, status: LiveStatus.lift, speedKmh: 12, recordedAt: at));
    await b.upsertLivePosition(LivePosition(
        userId: idB, groupId: g.id, lat: 47.35, lon: 13.40, status: LiveStatus.piste, speedKmh: 45, recordedAt: at));

    expect((await a.livePositions(g.id)).single.status, LiveStatus.piste, reason: 'one row per person');
    expect(await outsider.livePositions(g.id), isEmpty, reason: 'RLS');

    for (var i = 0; i < 100 && seen.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(seen.map((p) => p.userId).toSet(), {idB});
    expect(seen.last.status, LiveStatus.piste);

    // Pausing hides B and tells A.
    await b.setSharing(g.id, false);
    expect(await a.livePositions(g.id), isEmpty);
    for (var i = 0; i < 100 && removed.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(removed, [idB]);
    await stop();
    await b.setSharing(g.id, true);

    // Runs: upsert twice (growing run) keeps one row; delete works.
    Map<String, dynamic> run(String id, double distance) => {
          'client_id': id,
          'started_at': at.subtract(const Duration(minutes: 30)).toIso8601String(),
          'ended_at': at.subtract(const Duration(minutes: 25)).toIso8601String(),
          'piste_name': '7',
          'difficulty': 'intermediate',
          'distance_m': distance,
          'vertical_m': 320.0,
          'top_speed_kmh': 72.5,
        };
    await b.upsertRuns([run('r1', 1000), run('r2', 800)]);
    await b.upsertRuns([run('r1', 1500)]);
    await b.deleteRuns(['r2']);
    await a.upsertRuns([run('a1', 900)..['top_speed_kmh'] = 60.0]);

    final board = await a.leaderboard(g.id, at.subtract(const Duration(hours: 2)), at.add(const Duration(hours: 1)));
    final tim = board.firstWhere((r) => r.userId == idB);
    final leon = board.firstWhere((r) => r.userId == idA);
    expect(tim.runs, 1);
    expect(tim.distanceKm, closeTo(1.5, 0.001));
    expect(tim.topSpeedKmh, closeTo(72.5, 0.01));
    expect(leon.topSpeedKmh, closeTo(60, 0.01));
    expect(await outsider.leaderboard(g.id, at.subtract(const Duration(hours: 2)), at), isEmpty, reason: 'RLS');

    // Leaving removes your live position.
    await b.upsertLivePosition(LivePosition(
        userId: idB, groupId: g.id, lat: 47.35, lon: 13.40, status: LiveStatus.hut, recordedAt: at));
    await b.leaveGroup(g.id);
    expect(await a.livePositions(g.id), isEmpty);
  }, skip: skip, timeout: const Timeout(Duration(minutes: 1)));

  test('piste competitions: best time per member, RLS, bad entries ignored', () async {
    final a = phone(), b = phone(), outsider = phone();
    final idA = await a.ensureSignedIn();
    final idB = await b.ensureSignedIn();
    await outsider.ensureSignedIn();
    await a.saveProfile(const Profile(name: 'Leon', color: '#F97316'));
    await b.saveProfile(const Profile(name: 'Tim', color: '#D946EF'));
    await outsider.saveProfile(const Profile(name: 'Vreemde', color: '#FACC15'));
    final g = await a.createGroup(name: 'Wedstrijd', areaId: 'snow-space-salzburg');
    await b.joinGroup(g.code);

    final at = DateTime.now().toUtc();
    Map<String, dynamic> effort(String piste, double s) => {
          'piste_id': piste,
          'piste_name': piste == 'way/1' ? 'Hahnbaum' : 'Griessenkar',
          'piste_class': 'red',
          'length_m': 1800,
          'started_at': at.toIso8601String(),
          'seconds': s,
        };
    Map<String, dynamic> run(String id, List<Object> efforts) => {
          'client_id': id,
          'started_at': at.subtract(const Duration(minutes: 10)).toIso8601String(),
          'ended_at': at.subtract(const Duration(minutes: 5)).toIso8601String(),
          'distance_m': 1800.0,
          'vertical_m': 400.0,
          'top_speed_kmh': 70.0,
          'efforts': efforts,
        };
    await a.upsertRuns([
      run('a1', [effort('way/1', 110.5)]),
      run('a2', [effort('way/1', 101.2), effort('way/2', 80)]),
    ]);
    // A malformed entry (old or broken app) must not break the ranking.
    await b.upsertRuns([
      run('b1', [effort('way/1', 98.4), {'piste_id': 'way/1', 'seconds': 'snel'}]),
    ]);
    // An older app without efforts still uploads its runs.
    await b.upsertRuns([run('b2', [])..remove('efforts')]);

    final from = at.subtract(const Duration(hours: 1)), to = at.add(const Duration(hours: 1));
    final rows = await b.pisteRanking(g.id, from, to);
    final hahnbaum = rows.where((r) => r.pisteId == 'way/1').toList()
      ..sort((x, y) => x.bestSeconds.compareTo(y.bestSeconds));
    expect(hahnbaum.map((r) => r.userId), [idB, idA]);
    expect(hahnbaum.last.bestSeconds, closeTo(101.2, 0.01), reason: 'best of two attempts');
    expect(hahnbaum.last.attempts, 2);
    expect(rows.where((r) => r.pisteId == 'way/2').single.userId, idA);

    final competitions = PisteCompetition.fromRows(rows);
    expect(competitions.first.name, 'Hahnbaum');
    expect(competitions.first.placeOf(idA), 2);

    expect(await outsider.pisteRanking(g.id, from, to), isEmpty, reason: 'RLS');
  }, skip: skip, timeout: const Timeout(Duration(minutes: 1)));

  test('meetups: members see and remove them, outsiders cannot, Realtime tells', () async {
    final a = phone(), b = phone(), outsider = phone();
    await a.ensureSignedIn();
    await b.ensureSignedIn();
    await outsider.ensureSignedIn();
    await a.saveProfile(const Profile(name: 'Leon', color: '#F97316'));
    await b.saveProfile(const Profile(name: 'Tim', color: '#D946EF'));
    await outsider.saveProfile(const Profile(name: 'Vreemde', color: '#FACC15'));
    final g = await a.createGroup(name: 'Afspreken', areaId: 'snow-space-salzburg');
    await b.joinGroup(g.code);

    var changes = 0;
    final stop = await b.watchMeetups(g.id, () => changes++);
    await Future<void>.delayed(const Duration(seconds: 5));

    final at = DateTime.now().toUtc().add(const Duration(hours: 2));
    final m = Meetup(
        id: '0b9c5f9e-3c55-4a5e-9a51-${DateTime.now().millisecondsSinceEpoch.toString().padLeft(12, '0').substring(0, 12)}',
        groupId: g.id, lat: 47.34, lon: 13.39, place: 'Birkhahnalm', meetAt: at, note: 'Lunch');
    await a.upsertMeetup(m);
    await a.upsertMeetup(m); // sent twice from the outbox: still one

    final since = DateTime.now().toUtc().subtract(const Duration(hours: 1));
    final seen = await b.meetups(g.id, since);
    expect(seen.map((x) => x.place), ['Birkhahnalm']);
    expect(seen.single.note, 'Lunch');
    expect(await outsider.meetups(g.id, since), isEmpty, reason: 'RLS');

    // Someone outside the group cannot plant one in it.
    await expectLater(
      outsider.upsertMeetup(Meetup(
          id: 'f1f1f1f1-3c55-4a5e-9a51-000000000001', groupId: g.id, lat: 1, lon: 1, place: 'x', meetAt: at)),
      throwsA(isA<GroupException>()),
    );

    for (var i = 0; i < 100 && changes == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(changes, greaterThan(0), reason: 'Realtime');

    // "Gezien": Tim confirms (twice is fine); Leon sees it; an outsider cannot.
    final aId = await a.ensureSignedIn(), bId = await b.ensureSignedIn();
    expect((await a.meetups(g.id, since)).single.seenBy, isEmpty);
    changes = 0;
    await b.markMeetupSeen(m.id);
    await b.markMeetupSeen(m.id);
    final afterSeen = (await a.meetups(g.id, since)).single;
    expect(afterSeen.seenBy, {bId});
    expect(afterSeen.seenByUser(aId), isTrue, reason: 'the creator counts as seen');
    await expectLater(outsider.markMeetupSeen(m.id), throwsA(isA<GroupException>()));
    for (var i = 0; i < 100 && changes == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(changes, greaterThan(0), reason: 'Realtime tells about Gezien');

    await b.deleteMeetup(m.id);
    expect(await a.meetups(g.id, since), isEmpty, reason: 'any member may remove it');
    await stop();
  }, skip: skip, timeout: const Timeout(Duration(minutes: 1)));

  test('closing a vacation: only the maker, report, history, no more joining', () async {
    final a = phone(), b = phone(), outsider = phone();
    final idA = await a.ensureSignedIn(), idB = await b.ensureSignedIn();
    await outsider.ensureSignedIn();
    await a.saveProfile(const Profile(name: 'Leon', color: '#F97316'));
    await b.saveProfile(const Profile(name: 'Tim', color: '#D946EF'));
    await outsider.saveProfile(const Profile(name: 'Vreemde', color: '#FACC15'));
    final g = await a.createGroup(name: 'Afsluiten', areaId: 'snow-space-salzburg');
    expect(g.createdBy, idA);
    await b.joinGroup(g.code);

    final now = DateTime.now().toUtc();
    Map<String, dynamic> run(String id, double distance, double top, int minutesAgo) => {
          'client_id': id,
          'started_at': now.subtract(Duration(minutes: minutesAgo)).toIso8601String(),
          'ended_at': now.subtract(Duration(minutes: minutesAgo - 4)).toIso8601String(),
          'piste_name': '24b Kammabfahrt',
          'difficulty': 'intermediate',
          'distance_m': distance,
          'vertical_m': 300.0,
          'top_speed_kmh': top,
        };
    await a.upsertRuns([run('c1', 1200, 70, 30), run('c2', 2500, 65, 20)]);
    await b.upsertRuns([run('c3', 900, 88, 25)]);

    // Only the maker.
    await expectLater(b.closeGroup(g.id), throwsA(isA<GroupException>()));
    final closed = await a.closeGroup(g.id);
    expect(closed.isClosed, isTrue);
    expect((await a.closeGroup(g.id)).isClosed, isTrue, reason: 'twice is fine');

    final report = {for (final r in await b.groupReport(g.id)) r.userId: r};
    expect(report[idA]!.runs, 2);
    expect(report[idA]!.distanceKm, closeTo(3.7, 0.001));
    expect(report[idA]!.longestRunM, closeTo(2500, 0.1));
    expect(report[idA]!.days, 1);
    expect(report[idA]!.firstStartMin, isNotNull);
    expect(report[idB]!.topSpeedKmh, closeTo(88, 0.01));
    expect(await outsider.groupReport(g.id), isEmpty, reason: 'RLS');

    expect((await b.myGroups()).map((x) => x.id), contains(g.id));
    expect((await outsider.myGroups()).map((x) => x.id), isNot(contains(g.id)));

    // Closed: nobody new, no new meetups.
    await expectLater(outsider.joinGroup(g.code), throwsA(isA<GroupException>()));
    await expectLater(
      b.upsertMeetup(Meetup(
          id: 'c1c1c1c1-3c55-4a5e-9a51-${now.millisecondsSinceEpoch.toString().padLeft(12, '0').substring(0, 12)}',
          groupId: g.id, lat: 47.3, lon: 13.4, place: 'Te laat', meetAt: now.add(const Duration(hours: 1)))),
      throwsA(isA<GroupException>()),
    );
  }, skip: skip, timeout: const Timeout(Duration(minutes: 1)));

  test('no server: a Dutch offline message, no crash', () async {
    final dead = SupabaseGroupBackend(SupabaseClient('http://127.0.0.1:9', 'key'));
    await expectLater(
      dead.ensureSignedIn(),
      throwsA(isA<GroupException>().having((e) => e.message, 'message', GroupException.offline.message)),
    );
  });
}
