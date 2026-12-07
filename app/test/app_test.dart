import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/config/app_config.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/data/local/settings_store.dart';
import 'package:skitracker/data/remote/group_models.dart';
import 'package:skitracker/features/areas/areas_controller.dart';
import 'package:skitracker/features/group/group_controller.dart';
import 'package:skitracker/features/map/recording_launcher.dart';
import 'package:skitracker/tracking/recorder.dart';
import 'package:skitracker/features/home/home_shell.dart';
import 'package:skitracker/main.dart';
import 'package:skitracker/widgets/attribution_bar.dart';

import 'features/fakes.dart';
import 'features/group_fakes.dart';

const config = AppConfig(
  appEnv: 'test',
  supabaseUrl: 'http://127.0.0.1:54321',
  supabasePublishableKey: 'key',
  areasIndexUrl: 'http://localhost:8000/areas.json',
  enableGpsReplay: true,
);

late Recorder recorder;
late GroupController group;

RecordingLauncher launcherFor(AreasController c) =>
    RecordingLauncher(recorder: recorder, repository: c.repository, config: config);

void main() {
  setUp(() async {
    recorder = Recorder(db: AppDatabase(NativeDatabase.memory()));
    group = await groupController();
  });
  tearDown(() => recorder.db.close());

  testWidgets('first start without a downloaded area opens Gebieden', (tester) async {
    final c = controllerWith(FakeAreaStore(), [areaJson('ssz', 'Snow Space Salzburg')]);
    await tester.pumpWidget(SkiTrackerApp(config: config, areas: c, recorder: recorder, launcher: launcherFor(c), group: group));
    await c.load();
    await tester.pump();
    expect(find.text('Skigebieden'), findsOneWidget);
    for (final label in ['Kaart', 'Dag', 'Groep', 'Gebieden']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('with a downloaded area the app opens on the map', (tester) async {
    final store = FakeAreaStore();
    install(store, 'ssz', 'Snow Space Salzburg');
    final c = controllerWith(store, [areaJson('ssz', 'Snow Space Salzburg')]);
    await tester.pumpWidget(SkiTrackerApp(
      config: config,
      areas: c,
      recorder: recorder,
      launcher: launcherFor(c),
      group: group,
      home: HomeShell(
        areas: c,
        recorder: recorder,
        launcher: launcherFor(c),
        group: group,
        mapBuilder: (context, area) => Text('KAART ${area.name}'),
      ),
    ));
    await c.load();
    await tester.pump();
    expect(find.text('KAART Snow Space Salzburg'), findsOneWidget);

    await tester.tap(find.text('Gebieden'));
    await tester.pump();
    expect(find.text('Offline klaar'), findsOneWidget);
  });

  testWidgets('very first start asks only for a name, then opens Gebieden', (tester) async {
    final settings = MemorySettingsStore();
    group = await groupController(profile: null, settings: settings);
    final c = controllerWith(FakeAreaStore(), [areaJson('ssz', 'Snow Space Salzburg')]);
    await tester.pumpWidget(SkiTrackerApp(config: config, areas: c, recorder: recorder, launcher: launcherFor(c), group: group));
    await c.load();
    await tester.pump();
    expect(find.text('Je naam in de groep'), findsOneWidget);
    expect(find.text('Skigebieden'), findsNothing);

    final next = find.widgetWithText(FilledButton, 'Verder: kies je skigebied');
    expect(tester.widget<FilledButton>(next).onPressed, isNull, reason: 'no name yet');
    expect(find.textContaining('kleur'), findsNothing, reason: 'the group gives the color');
    await tester.enterText(find.byType(TextField), '  Sanne ');
    await tester.pump();
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.pumpAndSettle();

    expect(find.text('Skigebieden'), findsOneWidget);
    expect(settings.profile, const Profile(name: 'Sanne', color: '#F97316'));
  });

  testWidgets('map tab without an area explains what to do', (tester) async {
    final c = controllerWith(FakeAreaStore(), [areaJson('ssz', 'Snow Space Salzburg')]);
    await tester.pumpWidget(SkiTrackerApp(config: config, areas: c, recorder: recorder, launcher: launcherFor(c), group: group));
    await c.load();
    await tester.pump();
    await tester.tap(find.text('Kaart'));
    await tester.pump();
    expect(find.text('Nog geen kaart'), findsOneWidget);
    await tester.tap(find.text('Kies een gebied'));
    await tester.pump();
    expect(find.text('Skigebieden'), findsOneWidget);
  });

  testWidgets('attribution names all three sources', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: AttributionBar(text: '© OpenStreetMap · Protomaps · Mapterhorn')),
    ));
    await tester.tap(find.byType(AttributionBar));
    await tester.pumpAndSettle();
    expect(find.text('© OpenStreetMap-bijdragers'), findsOneWidget);
    expect(find.text('© Protomaps'), findsOneWidget);
    expect(find.text('© Mapterhorn'), findsOneWidget);
  });

  test('config defaults without dart-defines', () {
    final c = AppConfig.fromEnvironment();
    expect(c.appEnv, 'dev');
    expect(c.areasIndexUri, isNull);
  });
}
