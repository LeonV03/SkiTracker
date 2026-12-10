import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skitracker/config/app_config.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/features/map/recording_launcher.dart';
import 'package:skitracker/tracking/power/power_save.dart';
import 'package:skitracker/tracking/recorder.dart';

import 'fakes.dart';

class FakePowerSave implements PowerSave {
  FakePowerSave(this.on);
  final bool on;
  int opened = 0;

  @override
  Future<bool> isOn() async => on;

  @override
  Future<void> openSettings() async => opened++;
}

void main() {
  late Recorder recorder;
  setUp(() => recorder = Recorder(db: AppDatabase(NativeDatabase.memory())));
  tearDown(() => recorder.db.close());

  Future<void> run(WidgetTester tester, RecordingLauncher launcher) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => launcher.warnPowerSave(context),
          child: const Text('start'),
        ),
      ),
    ));
    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();
  }

  RecordingLauncher launcher(PowerSave p) => RecordingLauncher(
        recorder: recorder,
        repository: controllerWith(FakeAreaStore(), []).repository,
        config: const AppConfig(
          appEnv: 'test',
          supabaseUrl: '',
          supabasePublishableKey: '',
          areasIndexUrl: '',
          enableGpsReplay: false,
        ),
        powerSave: p,
      );

  testWidgets('no dialog when battery saver is off', (tester) async {
    await run(tester, launcher(FakePowerSave(false)));
    expect(find.text('Spaarstand staat aan'), findsNothing);
  });

  testWidgets('warns when battery saver is on and opens the settings', (tester) async {
    final p = FakePowerSave(true);
    await run(tester, launcher(p));
    expect(find.text('Spaarstand staat aan'), findsOneWidget);
    await tester.tap(find.text('Spaarstand uitzetten'));
    await tester.pumpAndSettle();
    expect(find.text('Spaarstand staat aan'), findsNothing);
    expect(p.opened, 1);
  });

  testWidgets('"Toch starten" closes the warning without opening settings', (tester) async {
    final p = FakePowerSave(true);
    await run(tester, launcher(p));
    await tester.tap(find.text('Toch starten'));
    await tester.pumpAndSettle();
    expect(find.text('Spaarstand staat aan'), findsNothing);
    expect(p.opened, 0);
  });
}
