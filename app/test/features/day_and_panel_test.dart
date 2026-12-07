import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/config/app_theme.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/features/day/day_screen.dart';
import 'package:skitracker/features/map/live_panel.dart';
import 'package:skitracker/tracking/analysis/gpx.dart';
import 'package:skitracker/tracking/recorder.dart';
import 'package:skitracker/widgets/format.dart';

import '../analysis/day_analysis_test.dart' show loadGeo;

Widget wrap(Widget child) => MaterialApp(theme: AppTheme.dark(), home: Scaffold(body: child));

void main() {
  test('Dutch formats', () {
    expect(metres(6120), '6.120 m');
    expect(metres(7240.4), '7.240 m');
    expect(km(38400), '38,4 km');
    expect(hoursMinutes(const Duration(hours: 2, minutes: 5)), '2u 05m');
    expect(hoursMinutes(const Duration(minutes: 51)), '51m');
    expect(clock(const Duration(hours: 3, minutes: 42, seconds: 10)), '3:42:10');
    expect(kmh(64.7), '65 km/u');
  });

  testWidgets('day screen shows the analysed test day', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final recorder = Recorder(db: db);
    await tester.runAsync(() async {
      final id = await db.startRecording(
          clientId: 'd', areaId: 'snow-space-salzburg', source: 'replay', at: DateTime.utc(2027, 1, 15));
      final pts = parseGpx(File('../testdata/flachau-testdag.gpx').readAsStringSync());
      await db.addPoints(id, [for (final p in pts) (p, 'run')]);
      await db.endRecording(id, DateTime.utc(2027, 1, 15, 13));
      await recorder.showLatest((_) async => loadGeo());
    });

    // A tall phone screen (390 wide), so the whole list is built.
    tester.view.physicalSize = const Size(390 * 3, 3000 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(DayScreen(recorder: recorder, areaName: (_) => 'Snow Space Salzburg')));
    expect(find.text('Vandaag'), findsOneWidget);
    expect(find.text('Snow Space Salzburg'), findsOneWidget);
    expect(find.text('Runs'), findsOneWidget);
    expect(find.text('13'), findsOneWidget);
    expect(find.text('Hoogtemeters omlaag'), findsOneWidget);
    expect(find.textContaining('pauze in een hut'), findsOneWidget);
    expect(find.text('RUNS'), findsOneWidget);
    expect(find.byKey(const Key('profile-range')), findsOneWidget, reason: 'highest and lowest point');
    expect(find.textContaining('Run 13'), findsOneWidget);
    // No downloaded area here: no map on the screen.
    expect(find.text('JOUW DAG OP DE KAART'), findsNothing);

    // With the area: the map of the day sits in the tab; a tap on a run shows that run.
    final shown = <int?>[];
    await tester.pumpWidget(wrap(DayScreen(
      recorder: recorder,
      dayMap: (context, analysis, selected) {
        shown.add(selected);
        return Text('kaart ${selected ?? 'dag'}');
      },
    )));
    expect(find.text('JOUW DAG OP DE KAART'), findsOneWidget);
    expect(find.text('kaart dag'), findsOneWidget);
    await tester.tap(find.textContaining('Run 3 ·'));
    await tester.pump();
    expect(find.text('kaart 2'), findsOneWidget);
    expect(find.text('Hele dag'), findsOneWidget);
    await tester.tap(find.textContaining('Run 3 ·'));
    await tester.pump();
    expect(find.text('kaart dag'), findsOneWidget, reason: 'second tap: whole day again');
    expect(shown, containsAllInOrder([null, 2, null]));
  });

  testWidgets('panel: start button when idle, totals while recording', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final recorder = Recorder(db: db);
    var started = 0;
    await tester.pumpWidget(wrap(LivePanel(recorder: recorder, onStart: () => started++)));
    expect(find.text('Start opname'), findsOneWidget);
    await tester.tap(find.text('Start opname'));
    expect(started, 1);

    // A restored recording shows as paused, with resume and stop.
    await tester.runAsync(() async {
      final id = await db.startRecording(
          clientId: 'p', areaId: 'snow-space-salzburg', source: 'gps', at: DateTime.utc(2027));
      final pts = parseGpx(File('../testdata/flachau-testdag.gpx').readAsStringSync()).take(1200);
      await db.addPoints(id, [for (final p in pts) (p, 'run')]);
      await recorder.restoreOpen((_) => loadGeo());
      await recorder.analyseNow();
    });
    await tester.pump();
    expect(find.text('Gepauzeerd'), findsOneWidget);
    expect(find.byTooltip('Opname hervatten'), findsOneWidget);
    expect(find.byTooltip('Opname stoppen'), findsOneWidget);
    expect(find.text('Topsnelheid'), findsOneWidget);
    expect(find.text('Runs'), findsOneWidget);
    await tester.pumpWidget(const SizedBox()); // dispose the panel's timer
  });

  test('height axis: at most five lines, round steps', () {
    expect(profileStep(180), 50);
    expect(profileStep(450), 100);
    expect(profileStep(900), 200);
    expect(profileStep(1250), 250);
    expect(profileStep(1900), 500);
  });
}
