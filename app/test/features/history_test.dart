import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/data/local/settings_store.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/data/remote/live_models.dart';
import 'package:skitracker/features/history/history_screen.dart';
import 'package:skitracker/features/history/vacation_report.dart';
import 'package:skitracker/features/history/vacation_report_screen.dart';

import 'group_fakes.dart';

ReportRow row(String id, String name,
        {double km = 0, double up = 0, int runs = 0, double top = 0, int days = 0, int? first, double longest = 0}) =>
    ReportRow(
        userId: id, name: name, color: '#F97316', distanceKm: km, verticalM: up, runs: runs, topSpeedKmh: top,
        days: days, firstStartMin: first, longestRunM: longest);

PisteRankRow piste(String pisteId, String userId, double seconds) => PisteRankRow(
    pisteId: pisteId, pisteName: pisteId, pisteClass: 'red', lengthM: 1000, userId: userId, name: userId,
    color: '#F97316', bestSeconds: seconds, attempts: 1);

void main() {
  group('vacation report', () {
    final rows = [
      row('tim', 'Tim', km: 120, up: 21000, runs: 80, top: 92, days: 6, first: 8 * 60 + 31, longest: 4200),
      row('me', 'Leon', km: 150, up: 19000, runs: 95, top: 81, days: 6, first: 9 * 60, longest: 3900),
      row('sam', 'Sam', km: 60, up: 9000, runs: 40, top: 70, days: 4, first: 8 * 60 + 2, longest: 2500),
      row('ian', 'Ian'),
    ];

    test('ranking, podium and totals', () {
      final r = VacationReport(rows);
      expect(r.members.map((m) => m.name), ['Leon', 'Tim', 'Sam', 'Ian']);
      expect(r.podium.map((m) => m.name), ['Leon', 'Tim', 'Sam']);
      expect(r.totalKm, 330);
      expect(r.totalVerticalM, 49000);
      expect(r.totalRuns, 215);
      expect(r.days, 6);
    });

    test('awards: one winner each, only with something to win', () {
      final r = VacationReport(rows, pistes: [
        piste('p1', 'tim', 60), piste('p1', 'me', 65),
        piste('p2', 'tim', 90), piste('p2', 'sam', 80),
        piste('p3', 'tim', 40),
      ]);
      final byTitle = {for (final a in r.awards) a.title: a};
      expect(byTitle['Snelheidsduivel']!.winner.name, 'Tim');
      expect(byTitle['Snelheidsduivel']!.value, '92 km/u');
      expect(byTitle['Kilometervreter']!.winner.name, 'Leon');
      expect(byTitle['Hoogtemeterkoning']!.winner.name, 'Tim');
      expect(byTitle['Runmachine']!.winner.name, 'Leon');
      expect(byTitle['Lange adem']!.winner.name, 'Tim');
      expect(byTitle['Vroege vogel']!.winner.name, 'Sam');
      expect(byTitle['Vroege vogel']!.value, '08:02');
      expect(byTitle['Pistekoning']!.winner.name, 'Tim');
      expect(byTitle['Pistekoning']!.value, '2 pistes');
      expect(byTitle['Doorzetter']!.winner.name, 'Leon', reason: 'tie on days: first name wins');
    });

    test('nothing skied: no awards, no podium, no crash', () {
      final r = VacationReport([row('a', 'Ann'), row('b', 'Bob')]);
      expect(r.isEmpty, isTrue);
      expect(r.awards, isEmpty);
      expect(r.podium, isEmpty);
      expect(r.comparisons, isEmpty);
    });

    test('fun comparisons', () {
      final c = VacationReport(rows).comparisons;
      expect(c, contains('Samen 7,8 keer een marathon geskied'));
      expect(c.any((s) => s.contains('Amsterdam – Parijs')), isTrue);
      expect(c, contains('Samen 5,5 keer de Mount Everest naar beneden'));
    });

    testWidgets('report screen shows podium and awards and shares an image', (tester) async {
      final backend = FakeGroupBackend()..reportRows = rows;
      final settings = MemorySettingsStore(profile: leon);
      final c = await groupController(backend: backend, settings: settings);
      await c.create(name: 'Flachau 2027', areaId: 'ssz');
      var shared = 0;
      await tester.pumpWidget(MaterialApp(
        home: VacationReportScreen(
          group: c.group!,
          controller: c,
          share: (png, text) async => shared++,
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Tussenstand'), findsOneWidget);
      expect(find.text('Flachau 2027'), findsOneWidget);
      expect(find.text('Snelheidsduivel'), findsOneWidget);
      expect(find.text('PODIUM · KILOMETERS'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('share-report')), 300, scrollable: find.byType(Scrollable).first);
      // Rendering the image needs real time, not the test clock.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('share-report')));
        for (var i = 0; i < 40 && shared == 0; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();
      expect(shared, 1);
    });
  });

  group('closing a vacation', () {
    test('only the maker can close; then read-only and in the history', () async {
      final backend = FakeGroupBackend();
      final c = await groupController(backend: backend, settings: MemorySettingsStore(profile: leon));
      await c.create(name: 'Flachau 2027', areaId: 'ssz');
      expect(c.isOwner, isTrue);
      expect(await c.closeGroup(), isTrue);
      expect(c.isClosed, isTrue);
      expect((await c.history()).single.isClosed, isTrue);

      await c.startNew();
      expect(c.group, isNull);
      expect((await c.history()).single.name, 'Flachau 2027', reason: 'still in the history');
    });

    test('a member who did not make it cannot close it', () async {
      final backend = FakeGroupBackend();
      backend.addGroup('K7Q4ZM', 'Flachau 2027', members: {'tim': const Profile(name: 'Tim', color: '#F97316')});
      final c = await groupController(backend: backend, settings: MemorySettingsStore(profile: leon));
      await c.join('K7Q4ZM');
      expect(c.isOwner, isFalse);
      expect(await c.closeGroup(), isFalse);
      expect(c.error, contains('Alleen wie de groep maakte'));
    });

    test('history and report stay on the phone for offline', () async {
      final backend = FakeGroupBackend()..reportRows = [row('me', 'Leon', km: 12, runs: 4)];
      final c = await groupController(backend: backend, settings: MemorySettingsStore(profile: leon));
      await c.create(name: 'Flachau 2027', areaId: 'ssz');
      final gid = c.group!.id;
      await c.history();
      await c.report(gid);
      backend.offline = true;
      expect((await c.history()).single.name, 'Flachau 2027');
      expect((await c.report(gid))!.single.distanceKm, 12);
    });

    test('the period runs from the day it was made until the end of the closing day', () {
      final g = Group(
          id: 'g', code: 'K7Q4ZM', name: 'x', areaId: 'a',
          createdAt: DateTime(2027, 1, 15, 14), closedAt: DateTime(2027, 1, 22, 15));
      final (from, to) = g.period(DateTime(2027, 2, 1));
      expect(from, DateTime(2027, 1, 15));
      expect(to, DateTime(2027, 1, 23), reason: 'a last run that afternoon still counts');
    });

    test('a start date in the future: an empty period, no error', () {
      final g = Group(id: 'g', code: 'K7Q4ZM', name: 'x', areaId: 'a', startsOn: DateTime(2027, 1, 30));
      final (from, to) = g.period(DateTime(2026, 12, 7, 21));
      expect(to, from);
    });
  });

  group('my days', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    testWidgets('days with their totals, newest first', (tester) async {
      await tester.runAsync(() async {
        // The 16th was stopped at lunch and started again: still one day.
        for (final (day, hour, km) in [(15, 9, 20.0), (16, 9, 31.5), (16, 13, 10.0)]) {
          final id = await db.startRecording(
              clientId: 'r$day-$hour', areaId: 'ssz', source: 'gps', at: DateTime(2027, 1, day, hour));
          await db.saveRuns(id, [
            RunsCompanion.insert(
                clientId: 'a$day-$hour', recordingId: id,
                startedAtMs: DateTime(2027, 1, day, hour, 10).millisecondsSinceEpoch,
                endedAtMs: DateTime(2027, 1, day, hour, 15).millisecondsSinceEpoch, piste: const Value('24b Kammabfahrt'),
                distanceM: km * 1000, verticalM: 3000, topSpeedKmh: 70 + day.toDouble()),
          ]);
        }
      });
      final c = await groupController(backend: FakeGroupBackend(), settings: MemorySettingsStore(profile: leon));
      RecordingSummary? opened;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: HistoryScreen(
            db: db,
            group: c,
            areaName: (_) => 'Snow Space Salzburg',
            onOpenDay: (r) async => opened = r,
            onOpenGroup: (_) async {},
          ),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      expect(find.text('Zaterdag 16 jan 2027'), findsOneWidget);
      expect(find.text('Vrijdag 15 jan 2027'), findsOneWidget);
      expect(find.text('Zaterdag 16 jan 2027'), findsOneWidget, reason: 'two recordings, one day');
      expect(find.textContaining('41,5 km · 2 runs ·'), findsOneWidget);
      final first = tester.getTopLeft(find.text('Zaterdag 16 jan 2027')).dy;
      expect(first, lessThan(tester.getTopLeft(find.text('Vrijdag 15 jan 2027')).dy), reason: 'newest first');
      await tester.tap(find.text('Vrijdag 15 jan 2027'));
      expect(opened?.recording.clientId, 'r15-9');
      await tester.tap(find.text('Zaterdag 16 jan 2027'));
      expect(opened?.recordings.map((r) => r.clientId), ['r16-9', 'r16-13']);
    });
  });

  group('deleting from the history', () {
    test('a closed group leaves my history only; an open one stays', () async {
      final backend = FakeGroupBackend();
      final c = await groupController(backend: backend, settings: MemorySettingsStore(profile: leon));
      await c.create(name: 'Flachau 2027', areaId: 'ssz');
      expect(await c.removeFromHistory(c.group!), isFalse, reason: 'still running');
      await c.closeGroup();
      expect(await c.removeFromHistory(c.group!), isTrue);
      expect(await c.history(), isEmpty);
      expect(c.group, isNull, reason: 'group tab is free again');
      expect(backend.memberships.values.single, contains('me'), reason: 'the others keep their report');
    });

    testWidgets('report: delete asks first', (tester) async {
      final backend = FakeGroupBackend();
      final c = await groupController(backend: backend, settings: MemorySettingsStore(profile: leon));
      await c.create(name: 'Flachau 2027', areaId: 'ssz');
      await c.closeGroup();
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => VacationReportScreen(group: c.group!, controller: c, canDelete: true))),
            child: const Text('open'),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('delete')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Weet je het zeker?'), findsOneWidget);
      await tester.tap(find.text('Annuleren'));
      await tester.pumpAndSettle();
      expect(c.group, isNotNull, reason: 'cancelled: nothing happens');
      await tester.tap(find.byKey(const Key('delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete')));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget, reason: 'back in the list');
      expect(await c.history(), isEmpty);
    });
  });
}
