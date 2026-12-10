import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/data/local/dev_options.dart';
import 'package:skitracker/data/local/settings_store.dart';
import 'package:skitracker/features/areas/areas_screen.dart';
import 'package:skitracker/features/map/live_panel.dart';
import 'package:skitracker/tracking/device/battery_watch.dart';
import 'package:skitracker/tracking/recorder.dart';

import 'device_fakes.dart';
import 'fakes.dart';
import 'recording_notification_test.dart' show FakeSource;
import '../analysis/day_analysis_test.dart' show loadGeo;

void main() {
  testWidgets('7 taps on the version turn the hidden Testrit on, and again off', (tester) async {
    final settings = MemorySettingsStore();
    final dev = DevOptions(settings: settings, device: FakeDevice(version: '1.2.5'));
    await dev.load();
    final c = controllerWith(FakeAreaStore(), [areaJson('ssz', 'Snow Space Salzburg')]);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: AreasScreen(controller: c, onOpenMap: (_) {}, dev: dev))));
    await c.load();
    await tester.pump();

    final version = find.text('SkiTracker 1.2.5');
    await tester.ensureVisible(version);
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.tap(version);
    }
    expect(dev.testRide, isFalse, reason: '6 taps are not enough');
    await tester.tap(version);
    await tester.pump();
    expect(dev.testRide, isTrue);
    expect(find.textContaining('Testrit staat aan'), findsOneWidget);
    expect(await settings.readCache('dev_test_ride'), 'true', reason: 'remembered after a restart');

    for (var i = 0; i < 7; i++) {
      await tester.tap(version);
    }
    await tester.pump();
    expect(dev.testRide, isFalse);
  });

  testWidgets('live panel: no Testrit button unless switched on; battery line while recording', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final recorder = Recorder(db: db, analysisEvery: const Duration(hours: 1));
    final battery = BatteryWatch(recorder: recorder, device: FakeDevice());

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: LivePanel(recorder: recorder, onStart: () {}, battery: battery)),
    ));
    expect(find.text('Start opname'), findsOneWidget);
    expect(find.textContaining('Testrit'), findsNothing);

    await tester.runAsync(() => recorder.start(areaId: 'ssz', geo: loadGeo(), source: FakeSource()));
    final now = DateTime.now();
    battery.add(BatterySample(now.subtract(const Duration(hours: 1)), 90));
    battery.add(BatterySample(now, 80));
    await tester.pump();
    expect(find.textContaining('Accu 80%'), findsOneWidget);

    await tester.runAsync(() async {
      await recorder.stop();
      await db.close();
    });
    battery.dispose();
  });
}
