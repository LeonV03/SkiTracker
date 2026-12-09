// Screenshots of the main screens on a small phone (360 x 760 dp), with the
// real fonts, to check the layout by eye. A layout overflow fails the test.
//
//   flutter test test_screens --update-goldens
//
// The PNGs land in test_screens/goldens/ (not in Git).
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/config/app_config.dart';
import 'package:skitracker/config/app_theme.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/data/local/settings_store.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/data/remote/live_models.dart';
import 'package:skitracker/features/group/friends_controller.dart';
import 'package:skitracker/features/group/leaderboard_controller.dart';
import 'package:skitracker/features/home/home_shell.dart';
import 'package:skitracker/features/map/friend_sheet.dart';
import 'package:skitracker/features/map/live_panel.dart';
import 'package:skitracker/features/map/recording_launcher.dart';
import 'package:skitracker/main.dart';
import 'package:skitracker/tracking/analysis/gpx.dart';
import 'package:skitracker/tracking/recorder.dart';

import '../test/analysis/day_analysis_test.dart' show loadGeo;
import '../test/features/fakes.dart';
import '../test/features/group_fakes.dart';

const config = AppConfig(
  appEnv: 'test',
  supabaseUrl: 'http://127.0.0.1:54321',
  supabasePublishableKey: 'key',
  areasIndexUrl: 'http://localhost:8000/areas.json',
  enableGpsReplay: false,
);

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  final flutterRoot = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final materialFonts = '$flutterRoot/bin/cache/artifacts/material_fonts';

  setUpAll(() async {
    await _font('Inter', ['assets/fonts/Inter.ttf']);
    await _font('SpaceGrotesk', ['assets/fonts/SpaceGrotesk.ttf']);
    await _font('MaterialIcons', ['$materialFonts/materialicons-regular.otf']);
    await _font('Roboto', ['$materialFonts/roboto-regular.ttf']);
  });

  final now = DateTime.now();
  final positions = [
    LivePosition(userId: 'tim', groupId: '', lat: 47.345, lon: 13.39, status: LiveStatus.lift,
        recordedAt: now.subtract(const Duration(minutes: 1)).toUtc()),
    LivePosition(userId: 'max', groupId: '', lat: 47.35, lon: 13.40, status: LiveStatus.hut,
        recordedAt: now.subtract(const Duration(minutes: 34)).toUtc()),
  ];

  for (final scale in [1.0, 1.3]) {
    final tag = scale == 1.0 ? '' : '-groot';

    testWidgets('all tabs$tag', (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 760 * 2);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final recorder = Recorder(db: db);
      final backend = FakeGroupBackend()
        ..board = const [
          LeaderboardRow(userId: 'me', name: 'Leon', color: '#F97316', topSpeedKmh: 81, distanceKm: 45.0, verticalM: 6620, runs: 20),
          LeaderboardRow(userId: 'tim', name: 'Tim', color: '#D946EF', topSpeedKmh: 87.4, distanceKm: 141.2, verticalM: 6480, runs: 22),
          LeaderboardRow(userId: 'max', name: 'Maximiliaan van den Berg', color: '#22C55E', topSpeedKmh: 102, distanceKm: 38.3, verticalM: 5100, runs: 19),
        ];
      final settings = MemorySettingsStore(profile: leon);
      final group = await groupController(backend: backend, settings: settings);
      final store = FakeAreaStore();
      install(store, 'snow-space-salzburg', 'Snow Space Salzburg');
      final areas = controllerWith(store, [areaJson('snow-space-salzburg', 'Snow Space Salzburg')]);
      late FriendsController friends;
      late LeaderboardController board;

      await tester.runAsync(() async {
        final g = backend.addGroup('K7Q4ZM', 'Flachau 2027', areaId: 'snow-space-salzburg', members: {
          'tim': const Profile(name: 'Tim', color: '#D946EF'),
          'max': const Profile(name: 'Maximiliaan van den Berg', color: '#22C55E'),
        });
        await group.join('K7Q4ZM');
        for (final p in positions) {
          backend.positions[p.userId] = LivePosition(
              userId: p.userId, groupId: g.id, lat: p.lat, lon: p.lon, status: p.status, recordedAt: p.recordedAt);
        }
        friends = FriendsController(db: db, group: group, backend: backend);
        board = LeaderboardController(group: group, settings: settings, backend: backend);
        friends.setForeground(true); // picks up the group
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await friends.refresh();
        await board.refresh();
        await areas.load();

        // A ski day and a test ride in the history.
        final pts = parseGpx(File('../testdata/flachau-testdag.gpx').readAsStringSync());
        final ride = await db.startRecording(clientId: 't', areaId: 'snow-space-salzburg', source: 'test', at: DateTime.utc(2027, 1, 14, 8));
        await db.addPoints(ride, [for (final p in pts.take(300)) (p, 'run')]);
        await db.endRecording(ride, DateTime.utc(2027, 1, 14, 9));
        final id = await db.startRecording(clientId: 'd', areaId: 'snow-space-salzburg', source: 'gps', at: DateTime.utc(2027, 1, 15, 8));
        await db.addPoints(id, [for (final p in pts) (p, 'run')]);
        await db.endRecording(id, DateTime.utc(2027, 1, 15, 13));
        await recorder.showLatest((_) async => loadGeo());
      });

      final launcher = RecordingLauncher(recorder: recorder, repository: areas.repository, config: config);
      await tester.pumpWidget(SkiTrackerApp(
        config: config,
        areas: areas,
        recorder: recorder,
        launcher: launcher,
        group: group,
        home: HomeShell(
          areas: areas,
          recorder: recorder,
          launcher: launcher,
          group: group,
          friends: friends,
          leaderboard: board,
          mapBuilder: (context, area) => Column(children: [
            const Expanded(child: ColoredBox(color: Color(0xFFE8EEF3), child: Center(child: Text('kaart')))),
            LivePanel(recorder: recorder, onStart: () {}, onStartTestRide: () {}),
          ]),
        ),
      ));
      await tester.pump();

      Future<void> shot(String tab, String name) async {
        await tester.tap(find.text(tab).last);
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await tester.pump();
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name$tag.png'));
      }

      await shot('Kaart', '1-kaart');
      await shot('Dag', '2-dag');
      await shot('Groep', '3-groep');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pump();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/3-groep-onder$tag.png'));
      await shot('Historie', '4-geschiedenis');
      await shot('Gebieden', '5-gebieden');

      await tester.pumpWidget(const SizedBox());
      friends.dispose();
    });

    testWidgets('panel during a test ride$tag', (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 760 * 2);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final recorder = Recorder(db: db);
      await tester.runAsync(() async {
        final id = await db.startRecording(clientId: 'p', areaId: 'snow-space-salzburg', source: 'test', at: DateTime.utc(2027));
        final pts = parseGpx(File('../testdata/flachau-testdag.gpx').readAsStringSync()).take(2400);
        await db.addPoints(id, [for (final p in pts) (p, 'run')]);
        await recorder.restoreOpen((_) => loadGeo());
        // ignore: invalid_use_of_visible_for_testing_member
        await recorder.analyseNow();
      });
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Column(children: [
            const Expanded(child: SizedBox()),
            LivePanel(recorder: recorder, onStart: () {}, onStartTestRide: () {}),
          ]),
        ),
      ));
      await tester.pump();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/7-paneel-testrit$tag.png'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('friend sheet$tag', (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 760 * 2);
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Column(children: [
            const Spacer(),
            for (final p in positions)
              FriendSheet(
                now: now,
                friend: Friend(
                  userId: p.userId,
                  name: p.userId == 'tim' ? 'Tim' : 'Maximiliaan van den Berg',
                  color: '#D946EF',
                  lat: p.lat,
                  lon: p.lon,
                  status: p.status,
                  speedKmh: 14,
                  recordedAt: p.recordedAt,
                ),
              ),
          ]),
        ),
      ));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/6-vriend$tag.png'));
    });
  }
}
