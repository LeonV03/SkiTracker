import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:skitracker/config/app_theme.dart';
import 'package:skitracker/data/local/settings_store.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/data/remote/live_models.dart';
import 'package:skitracker/features/group/group_controller.dart';
import 'package:skitracker/features/group/leaderboard_controller.dart';
import 'package:skitracker/features/group/group_screen.dart';
import 'package:skitracker/features/group/piste_competitions_view.dart';
import 'package:skitracker/widgets/format.dart';

import 'group_fakes.dart';

/// A cloud database where the piste_ranking migration has not run yet.
class _NoRankingBackend extends FakeGroupBackend {
  @override
  Future<List<PisteRankRow>> pisteRanking(String groupId, DateTime from, DateTime to) async =>
      throw const GroupException('Er ging iets mis op de server. Probeer het opnieuw.');
}

const tim = Profile(name: 'Tim', color: '#D946EF');

void main() {
  group('GroupCode', () {
    test('accepts spaces, dashes and lower case', () {
      expect(GroupCode.normalize(' k7q 4zm '), 'K7Q4ZM');
      expect(GroupCode.normalize('K7Q-4ZM'), 'K7Q4ZM');
      expect(GroupCode.isValid('k7q 4zm'), isTrue);
    });

    test('rejects wrong length and look-alike characters', () {
      expect(GroupCode.isValid('K7Q4Z'), isFalse);
      expect(GroupCode.isValid('K7Q4ZMX'), isFalse);
      for (final c in ['0', 'O', '1', 'I', 'L']) {
        expect(GroupCode.isValid('K7Q4Z$c'), isFalse, reason: c);
      }
    });

    test('formats in two halves', () {
      expect(GroupCode.format('K7Q4ZM'), 'K7Q 4ZM');
      expect(GroupCode.format('abc'), 'ABC');
    });

    test('alphabet matches the migration', () {
      expect(GroupCode.alphabet, 'ABCDEFGHJKMNPQRSTUVWXYZ23456789');
    });
  });

  test('invite text has name, readable code and optional download link', () {
    const g = Group(id: 'g', code: 'K7Q4ZM', name: 'Flachau 2027', areaId: 'ssz');
    final plain = inviteText(g);
    expect(plain, contains('"Flachau 2027"'));
    expect(plain, contains('Groepscode: K7Q 4ZM'));
    expect(plain, isNot(contains('downloaden')));
    expect(inviteText(g, inviteUrl: 'https://example.org/ski'), contains('App downloaden: https://example.org/ski'));
  });

  test('group dates survive the local store as plain dates', () {
    final g = Group.fromJson(
        {'id': 'g', 'code': 'K7Q4ZM', 'name': 'X', 'area_id': 'ssz', 'starts_on': '2027-01-30', 'ends_on': null});
    expect(g.toJson()['starts_on'], '2027-01-30');
    expect(Group.fromJson(g.toJson()).startsOn, DateTime(2027, 1, 30));
  });

  group('GroupController', () {
    test('creating a group sends the profile first and stores the group locally', () async {
      final backend = FakeGroupBackend();
      final settings = MemorySettingsStore(profile: leon);
      final c = await groupController(backend: backend, settings: settings);

      expect(await c.create(name: ' Flachau 2027 ', areaId: 'ssz'), isTrue);
      expect(backend.profiles['me'], leon);
      expect(settings.profileSynced, isTrue);
      expect(c.group!.name, 'Flachau 2027');
      expect(settings.group!.code, 'K7Q4ZM');
      expect(c.members.map((m) => m.name), ['Leon']);
      expect(c.userId, 'me');
    });

    test('joining works with a sloppy code and lists the members', () async {
      final backend = FakeGroupBackend();
      backend.addGroup('ABC234', 'Wagrain', members: {'tim': tim});
      final c = await groupController(backend: backend);

      expect(await c.join('abc 234'), isTrue);
      expect(c.group!.name, 'Wagrain');
      expect(c.members.map((m) => m.name), unorderedEquals(['Tim', 'Leon']));
    });

    test('server lost the profile (database reset): it is sent again and create works', () async {
      final backend = FakeGroupBackend();
      // The phone thinks the profile is on the server, but the server has none.
      final settings = MemorySettingsStore(profile: leon, profileSynced: true);
      final c = await groupController(backend: backend, settings: settings);

      expect(await c.create(name: 'Flachau 2027', areaId: 'ssz'), isTrue, reason: c.error);
      expect(c.error, isNull);
      expect(backend.profiles['me'], leon);
      expect(settings.profileSynced, isTrue);
      expect(c.members.map((m) => m.name), ['Leon']);
    });

    test('unknown or malformed code gives a Dutch error and keeps no group', () async {
      final backend = FakeGroupBackend();
      final c = await groupController(backend: backend);

      expect(await c.join('ZZZ999'), isFalse);
      expect(c.error, 'Geen groep gevonden met deze code.');
      expect(await c.join('12'), isFalse);
      expect(c.error, contains('6 tekens'));
      expect(c.group, isNull);
    });

    test('offline: create fails with a clear message, profile stays local', () async {
      final backend = FakeGroupBackend()..offline = true;
      final settings = MemorySettingsStore(profile: leon);
      final c = await groupController(backend: backend, settings: settings);

      await c.sync(); // must not throw
      expect(await c.create(name: 'X', areaId: 'ssz'), isFalse);
      expect(c.error, GroupException.offline.message);
      expect(settings.profileSynced, isFalse);

      backend.offline = false;
      await c.sync();
      expect(backend.profiles['me'], leon);
      expect(settings.profileSynced, isTrue);
    });

    test('changing the profile uploads it again', () async {
      final backend = FakeGroupBackend();
      final c = await groupController(backend: backend);
      await c.sync();
      await c.saveProfile(tim);
      expect(backend.profiles['me'], tim);
    });

    test('a saved group shows offline and is dropped when removed on the server', () async {
      final backend = FakeGroupBackend();
      final g = backend.addGroup('ABC234', 'Wagrain', members: {'me': leon});
      final settings = MemorySettingsStore(profile: leon, group: g, profileSynced: true);
      backend.offline = true;
      final c = await groupController(backend: backend, settings: settings);
      expect(c.group!.name, 'Wagrain');

      await c.sync();
      expect(c.group, isNotNull, reason: 'offline keeps the group');

      backend.offline = false;
      backend.memberships[g.id]!.remove('me');
      await c.sync();
      expect(c.group, isNull);
      expect(settings.group, isNull);
    });

    test('leaving clears the group', () async {
      final backend = FakeGroupBackend();
      final c = await groupController(backend: backend);
      await c.create(name: 'X', areaId: 'ssz');
      expect(await c.leave(), isTrue);
      expect(c.group, isNull);
      expect(backend.memberships.values.first, isEmpty);
    });

    test('without Supabase configured nothing is sent and the user is told', () async {
      final c = await groupController();
      expect(c.hasBackend, isFalse);
      expect(await c.join('ABC234'), isFalse);
      expect(c.error, GroupException.notConfigured.message);
    });
  });

  group('GroupScreen', () {
    Future<void> pump(WidgetTester tester, GroupController c, {String? areaId = 'ssz', ShareHandler? onShare}) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: GroupScreen(
            controller: c,
            areaId: areaId,
            areaName: (id) => id == 'ssz' ? 'Snow Space Salzburg' : null,
            onShare: onShare ?? (_) async => true,
          ),
        ),
      ));
    }

    testWidgets('leaderboard tabs and sharing switch', (tester) async {
      final backend = FakeGroupBackend()
        ..board = const [
          LeaderboardRow(userId: 'me', name: 'Leon', color: '#F97316', topSpeedKmh: 81, distanceKm: 45.0, verticalM: 6620, runs: 20),
          LeaderboardRow(userId: 'tim', name: 'Tim', color: '#D946EF', topSpeedKmh: 87.4, distanceKm: 41.2, verticalM: 6480, runs: 22),
        ];
      final settings = MemorySettingsStore(profile: leon);
      final c = await groupController(backend: backend, settings: settings);
      await c.create(name: 'Flachau 2027', areaId: 'ssz');
      final board = LeaderboardController(group: c, settings: settings, backend: backend);
      final shared = <bool>[];
      c.onSharingChanged = (_, on) async => shared.add(on);

      tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: GroupScreen(
            controller: c,
            areaId: 'ssz',
            areaName: (_) => 'Snow Space Salzburg',
            leaderboard: board,
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('87 km/u'), findsOneWidget);
      expect(find.text('Leon (jij)'), findsOneWidget);
      final rowsTop = tester.getTopLeft(find.text('Tim')).dy;
      expect(rowsTop, lessThan(tester.getTopLeft(find.text('Leon (jij)')).dy), reason: 'Tim is faster');

      expect(find.text('Hoogte'), findsNothing, reason: 'only speed, km and pistes');
      await tester.tap(find.text('Km'));
      await tester.pump();
      expect(tester.getTopLeft(find.text('Leon (jij)')).dy, lessThan(tester.getTopLeft(find.text('Tim')).dy));
      expect(find.text('41,2 km'), findsOneWidget);

      await tester.tap(find.text('Pistes'));
      await tester.pump();
      expect(find.text('Tim'), findsNothing, reason: 'the Pistes tab shows pistes, not members');
      expect(find.textContaining('Nog geen tijden'), findsOneWidget);
      await tester.tap(find.text('Km'));
      await tester.pump();

      await tester.tap(find.text('Locatie delen: aan'));
      await tester.pump();
      expect(find.text('Locatie delen: gepauzeerd'), findsOneWidget);
      expect(shared, [false]);
      expect(settings.sharing, isFalse);
      expect(find.textContaining('Schnaps'), findsNothing);
    });

    testWidgets('piste competitions: leader, my place, and the ranking sheet', (tester) async {
      PisteRankRow row(String piste, String user, String name, double s, {String cls = 'red'}) => PisteRankRow(
            pisteId: piste,
            pisteName: piste == 'w1' ? 'Hahnbaum' : 'Griessenkar',
            pisteClass: cls,
            lengthM: 1800,
            userId: user,
            name: name,
            color: '#D946EF',
            bestSeconds: s,
            attempts: 2,
          );
      final backend = FakeGroupBackend()
        ..pisteRows = [
          row('w1', 'tim', 'Tim', 98.4),
          row('w1', 'me', 'Leon', 104.0),
          row('w1', 'sam', 'Sam', 131.2),
          row('w2', 'me', 'Leon', 75.5, cls: 'blue'),
        ];
      final settings = MemorySettingsStore(profile: leon);
      final c = await groupController(backend: backend, settings: settings);
      await c.create(name: 'Flachau 2027', areaId: 'ssz');
      final board = LeaderboardController(group: c, settings: settings, backend: backend);

      tester.view.physicalSize = const Size(390 * 3, 1800 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: GroupScreen(
            controller: c,
            areaId: 'ssz',
            areaName: (_) => 'Snow Space Salzburg',
            leaderboard: board,
            pisteMap: (_, comp) => Text('kaart van ${comp.pisteId}'),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pistes'));
      await tester.pumpAndSettle();
      // Most contested piste first.
      expect(tester.getTopLeft(find.text('Hahnbaum')).dy, lessThan(tester.getTopLeft(find.text('Griessenkar')).dy));
      expect(find.text('1:38,4'), findsOneWidget);
      expect(find.textContaining('Jij: 2e van 3'), findsOneWidget);
      expect(find.textContaining('Jij staat bovenaan'), findsOneWidget);

      await tester.tap(find.text('Hahnbaum'));
      await tester.pumpAndSettle();
      expect(find.text('Leon (jij)'), findsWidgets);
      expect(find.textContaining('+5,6 s'), findsOneWidget);
      expect(find.text('2:11,2'), findsOneWidget);
      expect(find.text('kaart van w1'), findsOneWidget, reason: 'map of the piste in the ranking');
      final trophies = tester.widgetList<Icon>(find.byIcon(Icons.emoji_events)).map((i) => i.color).toSet();
      expect(trophies, containsAll([gold, silver, bronze]), reason: 'Tim, Leon and Sam');
    });

    test('a server without piste_ranking still shows the leaderboard', () async {
      final backend = _NoRankingBackend()
        ..board = const [
          LeaderboardRow(userId: 'me', name: 'Leon', color: '#F97316', topSpeedKmh: 81, distanceKm: 3, verticalM: 600, runs: 2),
        ];
      final settings = MemorySettingsStore(profile: leon);
      final c = await groupController(backend: backend, settings: settings);
      await c.create(name: 'Flachau 2027', areaId: 'ssz');
      final board = LeaderboardController(group: c, settings: settings, backend: backend);
      await board.refresh();
      expect(board.fromCache, isFalse);
      expect(board.rows.single.topSpeedKmh, 81);
      expect(board.competitions, isEmpty);
    });

    test('race time format', () {
      expect(raceTime(48.24), '48,2 s');
      expect(raceTime(98.4), '1:38,4');
      expect(raceTime(600.05), '10:00,1');
    });

    test('competitions keep the cached ranking without signal', () async {
      final backend = FakeGroupBackend()
        ..pisteRows = [
          const PisteRankRow(
              pisteId: 'w1', pisteName: 'Hahnbaum', pisteClass: 'red', lengthM: 1800,
              userId: 'me', name: 'Leon', color: '#F97316', bestSeconds: 90, attempts: 1),
        ];
      final settings = MemorySettingsStore(profile: leon);
      final c = await groupController(backend: backend, settings: settings);
      await c.create(name: 'Flachau 2027', areaId: 'ssz');
      final board = LeaderboardController(group: c, settings: settings, backend: backend);
      await board.refresh();
      expect(board.competitions.single.leader.bestSeconds, 90);
      backend.offline = true;
      await board.refresh();
      expect(board.fromCache, isTrue);
      expect(board.competitions.single.name, 'Hahnbaum');
    });

    testWidgets('create a group, then see code, QR and members', (tester) async {
      final c = await groupController(backend: FakeGroupBackend());
      await pump(tester, c);
      expect(find.text('Voor Snow Space Salzburg'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('group-name')), 'Flachau 2027');
      await tester.pump();
      await tester.tap(find.text('Groep maken'));
      await tester.pumpAndSettle();

      expect(find.text('Flachau 2027'), findsOneWidget);
      expect(find.text('1 lid · Snow Space Salzburg'), findsOneWidget);
      expect(find.text('K7Q 4ZM'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('Leon (jij)'), findsOneWidget);
    });

    testWidgets('join button waits for a valid code', (tester) async {
      final backend = FakeGroupBackend();
      backend.addGroup('ABC234', 'Wagrain', members: {'tim': tim});
      final c = await groupController(backend: backend);
      await pump(tester, c);

      FilledButton joinButton() => tester.widget(find.widgetWithText(FilledButton, 'Lid worden'));
      await tester.enterText(find.byKey(const Key('join-code')), 'abc');
      await tester.pump();
      expect(joinButton().onPressed, isNull);

      await tester.enterText(find.byKey(const Key('join-code')), 'abc 234');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Lid worden'));
      await tester.pumpAndSettle();
      expect(find.text('Wagrain'), findsOneWidget);
      expect(find.text('Tim'), findsOneWidget);
    });

    testWidgets('without a downloaded area a group cannot be made', (tester) async {
      final c = await groupController(backend: FakeGroupBackend());
      await pump(tester, c, areaId: null);
      expect(find.textContaining('Download eerst een skigebied'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Groep maken')).onPressed, isNull);
    });

    testWidgets('share sends the invite text; falls back to the clipboard', (tester) async {
      final backend = FakeGroupBackend();
      final c = await groupController(backend: backend);
      await c.create(name: 'Flachau 2027', areaId: 'ssz');

      String? shared;
      await pump(tester, c, onShare: (text) async {
        shared = text;
        return false;
      });
      await tester.tap(find.text('Deel via WhatsApp'));
      await tester.pumpAndSettle();
      expect(shared, contains('Groepscode: K7Q 4ZM'));
      expect(find.textContaining('klembord'), findsOneWidget);
    });

    testWidgets('offline error is shown on the screen', (tester) async {
      final backend = FakeGroupBackend()..offline = true;
      final c = await groupController(backend: backend);
      await pump(tester, c);
      await tester.enterText(find.byKey(const Key('join-code')), 'ABC234');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Lid worden'));
      await tester.pumpAndSettle();
      expect(find.text(GroupException.offline.message), findsOneWidget);
    });
  });

  group('colors given by the group', () {
    GroupMember m(String id, String color) => GroupMember(userId: id, name: id, color: color, sharing: true);

    test('earlier members keep theirs; I take the first free one', () {
      final members = [m('tim', '#F97316'), m('sam', '#D946EF'), m('me', '#F97316')];
      expect(assignColor(members, 'me', '#F97316'), '#84CC16');
      expect(assignColor(members, 'me', '#14B8A6'), '#14B8A6', reason: 'still free: keep it');
      expect(assignColor([m('me', '#F97316'), m('tim', '#F97316')], 'me', '#F97316'), '#F97316',
          reason: 'the first member never changes');
      final seven = [for (var i = 0; i < 6; i++) m('p$i', profileColors[i].$1), m('me', '#F97316')];
      expect(assignColor(seven, 'me', '#F97316'), profileColors[0].$1, reason: 'more than six: colors repeat');
    });

    test('an old blue color from the earlier palette is replaced', () {
      expect(assignColor([m('me', '#7DD3FC')], 'me', '#7DD3FC'), '#F97316');
      expect(assignColor([m('tim', '#F97316'), m('me', '#3B82F6')], 'me', '#3B82F6'), '#D946EF');
    });

    test('no friend color looks like my blue dot or a piste color', () {
      for (final (hex, label) in profileColors) {
        expect(['#0284C7', '#2563EB', '#DC2626', '#111827', '#7DD3FC', '#3B82F6'], isNot(contains(hex)), reason: label);
      }
    });

    test('joining gives me a free color, also on the server', () async {
      final backend = FakeGroupBackend();
      backend.addGroup('K7Q4ZM', 'Flachau 2027', members: {
        'tim': const Profile(name: 'Tim', color: '#F97316'),
        'sam': const Profile(name: 'Sam', color: '#D946EF'),
      });
      final settings = MemorySettingsStore(profile: leon);
      final c = await groupController(backend: backend, settings: settings);
      expect(await c.join('K7Q 4ZM'), isTrue);
      expect(c.profile!.color, '#84CC16');
      expect(backend.profiles['me']!.color, '#84CC16');
      expect(settings.profile!.color, '#84CC16');
      expect(c.members.map((x) => x.color), ['#F97316', '#D946EF', '#84CC16']);
    });
  });
}
